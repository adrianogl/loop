import importlib.util
import os
import unittest
from datetime import datetime, timezone
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import mock

os.environ["TZ"] = "America/Sao_Paulo"
import time
time.tzset()

SPEC = importlib.util.spec_from_file_location("auto_install", Path(__file__).with_name("auto_install.py"))
auto = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(auto)

EXPIRY = "2026-11-26T16:21:07Z"
DEVICES = [{"id": "a", "name": "iPhone do Adriano"}, {"id": "b", "name": "iPhone da Thaís"}]


def at(text):
    return datetime.fromisoformat(text).astimezone(timezone.utc)


class AutoInstallTests(unittest.TestCase):
    def test_reinstalls_from_four_days_before(self):
        state = {"a": {"expires": EXPIRY}, "b": {"expires": EXPIRY}}
        self.assertEqual(auto.due_devices(DEVICES, state, at("2026-11-21T12:00:00-03:00")), [])
        self.assertEqual(auto.due_devices(DEVICES, state, at("2026-11-22T12:00:00-03:00")), DEVICES)

    def test_device_without_state_is_due(self):
        self.assertEqual(auto.due_devices(DEVICES, {"a": {"expires": "2026-12-03T16:00:00Z"}}, at("2026-11-24T12:00:00-03:00")), [DEVICES[1]])

    def test_notifies_once_from_noon_two_days_before(self):
        entry = {"expires": EXPIRY}
        self.assertFalse(auto.should_notify(entry, at("2026-11-23T21:00:00-03:00")))
        self.assertFalse(auto.should_notify(entry, at("2026-11-24T11:59:00-03:00")))
        self.assertTrue(auto.should_notify(entry, at("2026-11-24T12:00:00-03:00")))
        self.assertFalse(auto.should_notify({"expires": EXPIRY, "notified_for": EXPIRY}, at("2026-11-25T21:00:00-03:00")))

    def test_failure_text_says_where_to_leave_the_device(self):
        self.assertEqual(
            auto.failure_text("iPhone da Thaís", auto.parse(EXPIRY)),
            "iPhone da Thaís sem renovar. Deixe desbloqueado na rede do Mac. O loop vence em 26/11 às 13:21.",
        )
        self.assertIn("num Wi-Fi, com o Tailscale ligado", auto.failure_text("iPad", auto.parse(EXPIRY), remote=True))

    def test_runs_only_between_seven_and_twenty_two(self):
        self.assertFalse(auto.within_hours(at("2026-11-24T06:59:00-03:00")))
        self.assertTrue(auto.within_hours(at("2026-11-24T07:00:00-03:00")))
        self.assertTrue(auto.within_hours(at("2026-11-24T21:59:00-03:00")))
        self.assertFalse(auto.within_hours(at("2026-11-24T22:00:00-03:00")))


class BuildReuseTests(unittest.TestCase):
    now = at("2026-11-20T12:00:00-03:00")

    def test_reuses_only_the_same_commit_with_a_fresh_profile(self):
        record = {"commit": "x", "expires": "2026-11-26T16:21:07Z"}
        self.assertTrue(auto.can_reuse_build(record, "x", self.now))
        self.assertFalse(auto.can_reuse_build(record, "y", self.now))
        self.assertFalse(auto.can_reuse_build(record, "x", at("2026-11-22T12:00:00-03:00")))
        self.assertFalse(auto.can_reuse_build(None, "x", self.now))

    def test_waits_before_repeating_a_broken_build(self):
        failure = {"commit": "x", "at": "2026-11-20T14:00:00Z"}
        self.assertTrue(auto.should_wait_to_build(failure, "x", self.now))
        self.assertFalse(auto.should_wait_to_build(failure, "y", self.now))
        self.assertFalse(auto.should_wait_to_build(failure, "x", at("2026-11-20T14:00:00-03:00")))

    def test_failed_build_gives_the_profiles_back(self):
        with TemporaryDirectory() as folder:
            profile = Path(folder) / "a.mobileprovision"
            profile.write_text("perfil")
            identifier = (None, f"TEAM.{auto.BUNDLE_ID}")
            with mock.patch.object(auto, "PROFILES_DIR", Path(folder)), mock.patch.object(auto, "profile_expiry", return_value=identifier):
                with mock.patch.object(auto, "compile_app", return_value=(None, auto.NO_ACCOUNT)):
                    self.assertEqual(auto.build({"team": "TEAM"}), (None, auto.NO_ACCOUNT))
                self.assertTrue(profile.exists())
                with mock.patch.object(auto, "compile_app", return_value=(auto.parse(EXPIRY), None)):
                    auto.build({"team": "TEAM"})
                self.assertFalse(profile.exists())


class RouteTests(unittest.TestCase):
    now = at("2026-11-24T12:00:00-03:00")
    status = {"BackendState": "Running", "Peer": {"k": {"Online": True, "TailscaleIPs": ["100.0.0.1"]}}}

    def routes(self, local, status):
        known = {"a": {"name": "iphone", "udid": "a", "vpnAddress": "100.0.0.1"}}
        with mock.patch.object(auto, "local_devices", return_value=local), mock.patch.object(auto, "bridges", return_value=known), \
                mock.patch.object(auto, "ensure_tailscale", return_value=status):
            return auto.reachable_devices(DEVICES, self.now)[0]

    def test_uses_the_bridge_only_for_registered_devices(self):
        self.assertEqual(self.routes(set(), self.status), {"a": {"local": False, "remote": "iphone"}})
        self.assertEqual(self.routes({"b"}, {"BackendState": "NeedsLogin"}), {"b": {"local": True, "remote": None}})

    def test_turns_tailscale_on_only_when_stopped(self):
        done = auto.subprocess.CompletedProcess([], 0, "", "")
        for state, calls in (("Stopped", 1), ("Running", 0), ("NeedsLogin", 0)):
            with mock.patch.object(auto, "tailscale_status", return_value={"BackendState": state}), \
                    mock.patch.object(auto, "run", return_value=done) as run, mock.patch.object(auto, "log"):
                auto.ensure_tailscale(self.now)
            self.assertEqual(run.call_count, calls)


class DeliverTests(unittest.TestCase):
    def deliver(self, route, local=(False, "erro"), ready=False, opens=True, remote=(True, "")):
        with mock.patch.object(auto, "install_local", return_value=local), mock.patch.object(auto, "bridge_ready", return_value=ready), \
                mock.patch.object(auto, "open_bridge", return_value=opens), mock.patch.object(auto, "install_remote", return_value=remote), \
                mock.patch.object(auto, "wake", return_value=True), mock.patch.object(auto, "run") as run:
            result = auto.deliver("loop.app", DEVICES[0], route)
        return result, [call.args[0][1:] for call in run.call_args_list]

    def test_local_install_leaves_the_bridge_alone(self):
        self.assertEqual(self.deliver({"local": True, "remote": "iphone"}, local=(True, "")), ((True, "", True, "rede local"), []))

    def test_falls_back_to_the_bridge_and_closes_it(self):
        self.assertEqual(self.deliver({"local": True, "remote": "iphone"}), ((True, "", True, "ponte"), [["down", "iphone"]]))

    def test_closes_the_bridge_when_it_never_connects(self):
        result, calls = self.deliver({"local": False, "remote": "iphone"}, opens=False)
        self.assertEqual((result[0], result[1]), (False, "a ponte não conectou"))
        self.assertEqual(calls, [["down", "iphone"]])

    def test_keeps_a_bridge_that_was_already_open(self):
        self.assertEqual(self.deliver({"local": False, "remote": "iphone"}, ready=True)[1], [])

    def test_bridge_is_tried_twice(self):
        with mock.patch.object(auto, "run"), mock.patch.object(auto, "bridge_ready", side_effect=[False, True]) as ready:
            self.assertTrue(auto.open_bridge("iphone"))
        self.assertEqual(ready.call_count, 2)


class RenewTests(unittest.TestCase):
    now = at("2026-11-24T12:00:00-03:00")

    def renew(self, state, routes, build, in_hours=True):
        sent = []
        with mock.patch.object(auto, "reachable_devices", return_value=(routes, {"a"})), mock.patch.object(auto, "ready_build", return_value=build) as ready, \
                mock.patch.object(auto, "deliver", return_value=(True, "", True, "ponte")), mock.patch.object(auto, "save_state"), \
                mock.patch.object(auto, "log"), mock.patch.object(auto, "within_hours", return_value=in_hours), mock.patch.object(auto, "notify", side_effect=lambda config, text, name: sent.append(name)):
            auto.renew({"worktree": "/tmp"}, state, [DEVICES[0]], self.now)
        return sent, ready.call_count

    def test_does_not_build_when_nothing_is_reachable_but_still_notifies(self):
        self.assertEqual(self.renew({"a": {"expires": EXPIRY}}, {}, (None, None)), (["iPhone do Adriano"], 0))

    def test_success_records_the_new_expiry(self):
        state = {"a": {"expires": EXPIRY}}
        sent, _ = self.renew(state, {"a": {"local": False, "remote": "iphone"}}, (auto.parse("2026-12-01T12:00:00Z"), None))
        self.assertEqual((sent, state["a"]), ([], {"expires": "2026-12-01T12:00:00Z"}))

    def test_does_not_install_after_hours_when_the_build_was_slow(self):
        state = {"a": {"expires": "2026-11-28T16:00:00Z"}}
        routes = {"a": {"local": True, "remote": None}}
        self.renew(state, routes, (auto.parse("2026-12-01T12:00:00Z"), None), in_hours=False)
        self.assertEqual(state["a"], {"expires": "2026-11-28T16:00:00Z"})

    def test_missing_account_is_notified_once_a_day(self):
        state = {"a": {"expires": "2026-11-28T16:00:00Z"}}
        routes = {"a": {"local": True, "remote": None}}
        self.assertEqual(self.renew(state, routes, (None, f"error: {auto.NO_ACCOUNT}"))[0], ["Xcode"])
        self.assertEqual(self.renew(state, routes, (None, f"error: {auto.NO_ACCOUNT}"))[0], [])


class ForceTests(unittest.TestCase):
    def test_force_installs_every_device_even_when_none_is_due(self):
        devices = [{"id": "a", "name": "A"}, {"id": "b", "name": "B"}]
        state = {"a": {"expires": "2026-12-30T12:00:00Z"}, "b": {"expires": "2026-12-30T12:00:00Z"}}
        now = datetime(2026, 12, 20, 12, tzinfo=timezone.utc)
        self.assertEqual(auto.devices_to_install(devices, state, now, False), [])
        self.assertEqual(auto.devices_to_install(devices, state, now, True), devices)


if __name__ == "__main__":
    unittest.main()
