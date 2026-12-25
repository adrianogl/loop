import argparse
import fcntl
import json
import plistlib
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

CONFIG_DIR = Path.home() / ".config/loop"
if not CONFIG_DIR.is_dir():
    CONFIG_DIR = Path.home() / ".config/training-sync"
CONFIG_FILE = CONFIG_DIR / "auto-install.json"
STATE_FILE = CONFIG_DIR / "auto-install-state.json"
LOG_FILE = CONFIG_DIR / "auto-install.log"
LOCK_FILE = CONFIG_DIR / "auto-install.lock"
PROFILES_DIR = Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles"
APP_PATH = "DerivedData/Build/Products/Release-iphoneos/loop.app"
BUNDLE_PREFIX = "dev.aglv.loop"
BUNDLE_ID = BUNDLE_PREFIX
REINSTALL_DAYS = 4
NOTIFY_DAYS = 2
NOTIFY_HOUR = 12
FIRST_HOUR = 7
LAST_HOUR = 22
FRESH_BUILD_DAYS = 5
BUILD_RETRY = timedelta(hours=3)
BUILD_KEY = "_build"
FAILURE_KEY = "_build_failure"
ACCOUNT_KEY = "_account_notified"
NO_ACCOUNT = "No Accounts"
TAILSCALE = "/usr/local/bin/tailscale"
ROAMRUN = "/opt/homebrew/bin/roamrun"
BRIDGE_ATTEMPTS = 2
BRIDGE_WAIT = 45
COMMAND_TIMEOUT = 60
INSTALL_TIMEOUT = 300
REMOTE_INSTALL_TIMEOUT = 1200
BUILD_TIMEOUT = 1800
TIMED_OUT = 124
MISSING = 127
TITLE = "loop · instalação"
IMESSAGE_SCRIPT = """on run argv
  tell application "Messages"
    set target to participant (item 2 of argv) of (1st account whose service type = iMessage)
    send (item 1 of argv) to target
  end tell
end run"""
NOTIFICATION_SCRIPT = """on run argv
  display notification (item 1 of argv) with title (item 2 of argv) subtitle (item 3 of argv)
end run"""


def days_left(expiry, now):
    return (expiry.astimezone().date() - now.astimezone().date()).days


def due_devices(devices, state, now):
    due = []
    for device in devices:
        expiry = parse(state.get(device["id"], {}).get("expires"))
        if expiry is None or days_left(expiry, now) <= REINSTALL_DAYS:
            due.append(device)
    return due


def devices_to_install(devices, state, now, force):
    return list(devices) if force else due_devices(devices, state, now)


def should_notify(entry, now):
    expiry = parse(entry.get("expires"))
    if expiry is None or entry.get("notified_for") == entry.get("expires"):
        return False
    return days_left(expiry, now) <= NOTIFY_DAYS and now.astimezone().hour >= NOTIFY_HOUR


def failure_text(name, expiry, remote=False):
    local = expiry.astimezone()
    where = "num Wi-Fi, com o Tailscale ligado" if remote else "na rede do Mac"
    return f"{name} sem renovar. Deixe desbloqueado {where}. O loop vence em {local:%d/%m} às {local:%H:%M}."


def account_text():
    return "O Xcode está sem a sua conta Apple, e o loop não renova. Entre de novo em Xcode › Settings › Accounts."


def within_hours(now):
    return FIRST_HOUR <= now.astimezone().hour < LAST_HOUR


def can_reuse_build(record, commit, now):
    expiry = parse((record or {}).get("expires"))
    return expiry is not None and record.get("commit") == commit and days_left(expiry, now) >= FRESH_BUILD_DAYS


def should_wait_to_build(failure, commit, now):
    if not failure or failure.get("commit") != commit:
        return False
    return now - parse(failure["at"]) < BUILD_RETRY


def should_notify_account(state, now):
    return state.get(ACCOUNT_KEY) != f"{now.astimezone():%Y-%m-%d}"


def parse(value):
    if not value:
        return None
    return datetime.fromisoformat(value.replace("Z", "+00:00"))


def iso(value):
    return value.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def log(message, now):
    LOG_FILE.parent.mkdir(parents=True, exist_ok=True)
    with LOG_FILE.open("a", encoding="utf-8") as file:
        file.write(f"{now.astimezone():%Y-%m-%d %H:%M} {message}\n")
    if sys.stdout.isatty():
        print(message)


def run(command, cwd=None, timeout=COMMAND_TIMEOUT):
    try:
        return subprocess.run(command, cwd=cwd, capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return subprocess.CompletedProcess(command, TIMED_OUT, "", f"{command[0]} passou de {timeout} s")
    except FileNotFoundError:
        return subprocess.CompletedProcess(command, MISSING, "", f"{command[0]} não encontrado")


def run_json(command):
    result = run(command)
    try:
        return json.loads(result.stdout)
    except ValueError:
        return None


def local_devices():
    with tempfile.TemporaryDirectory() as folder:
        output = Path(folder) / "devices.json"
        run(["xcrun", "devicectl", "list", "devices", "--json-output", str(output)])
        try:
            devices = json.loads(output.read_text("utf-8"))["result"]["devices"]
        except (OSError, ValueError, KeyError):
            return set()
    return {
        device["hardwareProperties"].get("udid") for device in devices
        if device["connectionProperties"].get("tunnelState", "unavailable") != "unavailable"
    }


def bridges():
    return {device["udid"]: device for device in run_json([ROAMRUN, "devices", "--json"]) or [] if device.get("udid")}


def tailscale_status():
    return run_json([TAILSCALE, "status", "--json"]) or {}


def ensure_tailscale(now):
    status = tailscale_status()
    if status.get("BackendState") == "Stopped":
        result = run([TAILSCALE, "up"])
        log("Tailscale do Mac estava parado: " + ("ligado de novo" if result.returncode == 0 else "não ligou"), now)
        status = tailscale_status()
    return status


def online_addresses(status):
    if status.get("BackendState") != "Running":
        return set()
    return {address for peer in (status.get("Peer") or {}).values() if peer.get("Online") for address in peer.get("TailscaleIPs") or []}


def reachable_devices(due, now):
    local = local_devices()
    known = bridges()
    online = online_addresses(ensure_tailscale(now)) if any(device["id"] in known for device in due) else set()
    routes = {}
    for device in due:
        bridge = known.get(device["id"])
        remote = bridge["name"] if bridge and bridge.get("vpnAddress") in online else None
        if device["id"] in local or remote:
            routes[device["id"]] = {"local": device["id"] in local, "remote": remote}
    return routes, set(known)


def bridge_ready(name, wait=0):
    command = [ROAMRUN, "status", name] + (["--wait", str(wait)] if wait else [])
    return run(command, timeout=wait + COMMAND_TIMEOUT).returncode == 0


def open_bridge(name):
    for _ in range(BRIDGE_ATTEMPTS):
        run([ROAMRUN, "up", name, "-d"])
        if bridge_ready(name, BRIDGE_WAIT):
            return True
        run([ROAMRUN, "down", name])
    return False


def profile_expiry(profile):
    decoded = run(["security", "cms", "-D", "-i", str(profile)])
    if decoded.returncode != 0:
        return None, None
    data = plistlib.loads(decoded.stdout.encode())
    identifier = data.get("Entitlements", {}).get("application-identifier", "")
    expiry = data.get("ExpirationDate")
    if expiry is not None and expiry.tzinfo is None:
        expiry = expiry.replace(tzinfo=timezone.utc)
    return expiry, identifier


def set_aside_profiles(team, folder):
    for profile in PROFILES_DIR.glob("*.mobileprovision"):
        _, identifier = profile_expiry(profile)
        if (identifier or "").startswith(f"{team}.{BUNDLE_PREFIX}"):
            shutil.move(str(profile), str(Path(folder) / profile.name))


def restore_profiles(folder):
    for profile in Path(folder).glob("*.mobileprovision"):
        target = PROFILES_DIR / profile.name
        if not target.exists():
            shutil.move(str(profile), str(target))


def prepare_worktree(config):
    worktree = Path(config["worktree"])
    if not worktree.exists():
        result = run(["git", "-C", config["repo"], "worktree", "add", "--detach", str(worktree), "origin/main"])
        if result.returncode != 0:
            return result.stderr.strip()
    for command in (["git", "fetch", "-q", "origin"], ["git", "checkout", "-q", "--detach", "--force", "origin/main"]):
        result = run(command, cwd=worktree)
        if result.returncode != 0:
            return result.stderr.strip()
    return None


def current_commit(config):
    return run(["git", "rev-parse", "HEAD"], cwd=config["worktree"]).stdout.strip()


def build(config):
    with tempfile.TemporaryDirectory() as folder:
        expiry = None
        try:
            set_aside_profiles(config["team"], folder)
            expiry, error = compile_app(config)
        finally:
            if expiry is None:
                restore_profiles(folder)
    return expiry, error


def compile_app(config):
    worktree = Path(config["worktree"])
    generated = run([config.get("xcodegen", "/opt/homebrew/bin/xcodegen"), "generate", "--spec", "project.yml", "--project", ".", "--quiet"], cwd=worktree)
    if generated.returncode != 0:
        return None, generated.stderr.strip()
    run(["rm", "-rf", "DerivedData/Build/Products/Release-iphoneos"], cwd=worktree)
    built = run([
        "xcodebuild", "-project", "loop.xcodeproj", "-scheme", "loop", "-configuration", "Release", "-destination", "generic/platform=iOS",
        "-derivedDataPath", "DerivedData", f"DEVELOPMENT_TEAM={config['team']}", "-allowProvisioningUpdates", "build",
    ], cwd=worktree, timeout=BUILD_TIMEOUT)
    if built.returncode != 0 or "BUILD SUCCEEDED" not in built.stdout:
        errors = [line for line in built.stdout.splitlines() if "error:" in line][:3]
        return None, " | ".join(errors) or built.stderr.strip() or "xcodebuild falhou"
    expiry, _ = profile_expiry(worktree / APP_PATH / "embedded.mobileprovision")
    return expiry, None if expiry else "build sem perfil de instalação"


def ready_build(config, state, now):
    app = Path(config["worktree"]) / APP_PATH
    error = prepare_worktree(config)
    if error:
        return None, error
    commit = current_commit(config)
    record = state.get(BUILD_KEY)
    if can_reuse_build(record, commit, now) and app.is_dir():
        return parse(record["expires"]), None
    if should_wait_to_build(state.get(FAILURE_KEY), commit, now):
        return None, None
    state.pop(BUILD_KEY, None)
    expiry, error = build(config)
    if expiry:
        state[BUILD_KEY] = {"commit": commit, "expires": iso(expiry)}
        state.pop(FAILURE_KEY, None)
        state.pop(ACCOUNT_KEY, None)
    elif NO_ACCOUNT not in error:
        state[FAILURE_KEY] = {"commit": commit, "at": iso(now)}
    return expiry, error


def install_local(app, device):
    result = run(["xcrun", "devicectl", "device", "install", "app", "--device", device["id"], str(app)], timeout=INSTALL_TIMEOUT)
    return outcome(result)


def install_remote(app, name):
    return outcome(run([ROAMRUN, "install", name, str(app)], timeout=REMOTE_INSTALL_TIMEOUT))


def outcome(result):
    if result.returncode == 0 and "App installed" in result.stdout:
        return True, ""
    lines = (result.stderr or result.stdout).strip().splitlines()
    return False, next((line.strip() for line in lines if "error" in line.lower()), lines[-1].strip() if lines else "sem resposta")


def deliver(app, device, route):
    ok, detail, awake = False, "", False
    if route["local"]:
        ok, detail = install_local(app, device)
        if ok:
            return True, "", wake(device), "rede local"
    name = route["remote"]
    if not name:
        return False, detail, False, "rede local"
    was_ready = bridge_ready(name)
    try:
        if not was_ready and not open_bridge(name):
            return False, "a ponte não conectou", False, "ponte"
        ok, detail = install_remote(app, name)
        awake = ok and wake(device)
    finally:
        if not was_ready:
            run([ROAMRUN, "down", name])
    return ok, detail, awake, "ponte"


def wake(device):
    return run(["xcrun", "devicectl", "device", "process", "launch", "--no-activate", "--device", device["id"], BUNDLE_ID]).returncode == 0


def notify(config, text, name):
    subprocess.run(["osascript", "-e", NOTIFICATION_SCRIPT, text, TITLE, name])
    if config.get("imessage"):
        subprocess.run(["osascript", "-e", IMESSAGE_SCRIPT, f"loop: {text}", config["imessage"]])


def load(path, default):
    return json.loads(path.read_text("utf-8")) if path.exists() else default


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--force", action="store_true", help="reinstala em todos os aparelhos, sem olhar a validade")
    parser.add_argument("--init-expiry", help="grava esta validade (ISO) para todos os aparelhos e sai")
    parser.add_argument("--test-notify", action="store_true", help="manda uma notificação e um iMessage de teste e sai")
    args = parser.parse_args()
    now = datetime.now(timezone.utc)
    config = load(CONFIG_FILE, None)
    if config is None:
        print(f"falta {CONFIG_FILE}", file=sys.stderr)
        return 1
    state = load(STATE_FILE, {})
    if args.init_expiry:
        for device in config["devices"]:
            state[device["id"]] = {"expires": args.init_expiry}
        STATE_FILE.write_text(json.dumps(state, indent=2) + "\n", "utf-8")
        log(f"validade inicial {args.init_expiry} para {len(config['devices'])} aparelhos", now)
        return 0
    if args.test_notify:
        notify(config, "teste do aviso de reinstalação. Nada a fazer.", "teste")
        return 0
    due = devices_to_install(config["devices"], state, now, args.force)
    if args.dry_run:
        show_plan(due, now)
        return 0
    if not due or not (args.force or within_hours(now)):
        return 0
    with LOCK_FILE.open("w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            log("outra reinstalação em andamento", now)
            return 0
        renew(config, state, due, now, args.force)
    return 0


def show_plan(due, now):
    if not due:
        print("nada a reinstalar")
        return
    local, known = local_devices(), bridges()
    online = online_addresses(tailscale_status())
    for device in due:
        bridge = known.get(device["id"])
        if device["id"] in local:
            route = "pela rede local"
        elif bridge and bridge.get("vpnAddress") in online:
            route = "pela ponte"
        else:
            route = "fora de alcance"
        print(f"{device['name']}: {route}")


def renew(config, state, due, now, force=False):
    routes, remote_ids = reachable_devices(due, now)
    if routes:
        try:
            expiry, error = ready_build(config, state, now)
            if error:
                log(f"build falhou: {error}", now)
                if NO_ACCOUNT in error and should_notify_account(state, now):
                    notify(config, account_text(), "Xcode")
                    state[ACCOUNT_KEY] = f"{now.astimezone():%Y-%m-%d}"
            if expiry:
                install_reachable(config, state, [device for device in due if device["id"] in routes], routes, expiry, force)
        finally:
            save_state(state)
    for device in due:
        entry = state.setdefault(device["id"], {})
        if should_notify(entry, now):
            notify(config, failure_text(device["name"], parse(entry["expires"]), device["id"] in remote_ids), device["name"])
            entry["notified_for"] = entry["expires"]
            log(f"{device['name']}: aviso enviado", now)
    save_state(state)


def install_reachable(config, state, devices, routes, expiry, force):
    app = Path(config["worktree"]) / APP_PATH
    for device in devices:
        moment = datetime.now(timezone.utc)
        if not force and not within_hours(moment):
            log(f"{device['name']}: fica para amanhã, passou das {LAST_HOUR}h", moment)
            continue
        ok, detail, awake, route = deliver(app, device, routes[device["id"]])
        moment = datetime.now(timezone.utc)
        if ok:
            state[device["id"]] = {"expires": iso(expiry)}
            opened = "app aberto em segundo plano" if awake else "app não abriu, avisa na próxima abertura"
            log(f"{device['name']}: instalado por {route}, vence em {expiry.astimezone():%d/%m %H:%M}, {opened}", moment)
        else:
            log(f"{device['name']}: falhou por {route} ({detail})", moment)


def save_state(state):
    temporary = STATE_FILE.with_suffix(".tmp")
    temporary.write_text(json.dumps(state, indent=2) + "\n", "utf-8")
    temporary.replace(STATE_FILE)


if __name__ == "__main__":
    sys.exit(main())
