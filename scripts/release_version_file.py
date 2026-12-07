import argparse
import json
import re
from datetime import date
from pathlib import Path

MAX_NOTES = 3
MAX_HISTORY = 10
PREFIX = re.compile(r"^(feat|fix)(\([^)]*\))?!?:\s*")
COMMIT_SEPARATOR = "\x1e"
FIELDS = {"novidade": "titulo", "detalhe": "detalhe", "onde": "onde"}
FIELD = re.compile(r"^(Novidade|Detalhe|Onde):\s*(.+)$", re.IGNORECASE)


PROPER_NOUNS = [
    ("garmin connect", "Garmin Connect"),
    ("connect iq", "Connect IQ"),
    ("apple watch", "Apple Watch"),
    ("apple saúde", "Apple Saúde"),
    ("mfit", "MFIT"),
    ("garmin", "Garmin"),
    ("strava", "Strava"),
    ("claude", "Claude"),
    ("iphone", "iPhone"),
    ("ipad", "iPad"),
    ("vo2", "VO2"),
    ("fc", "FC"),
    ("mcp", "MCP"),
]
PROPER_NOUN_PATTERN = re.compile(
    r"(?<!\w)(" + "|".join(re.escape(raw) for raw, _ in PROPER_NOUNS) + r")(?!\w)", re.IGNORECASE)
PROPER_NOUN_BY_KEY = {raw.lower(): fixed for raw, fixed in PROPER_NOUNS}


BRAND = "loop"


def format_note(text):
    fixed = PROPER_NOUN_PATTERN.sub(lambda match: PROPER_NOUN_BY_KEY[match.group(1).lower()], text)
    if not fixed or fixed.startswith(BRAND):
        return fixed
    return fixed[0].upper() + fixed[1:]


def notes_from(subjects):
    notes = []
    for subject in subjects.splitlines():
        text = PREFIX.sub("", subject.strip())
        if text and text not in notes:
            notes.append(format_note(text))
    return notes[:MAX_NOTES]


def highlight_from(commit):
    lines = commit.strip().splitlines()
    if not lines or not PREFIX.match(lines[0].strip()):
        return None
    highlight = {"titulo": format_note(PREFIX.sub("", lines[0].strip()))}
    for line in lines[1:]:
        match = FIELD.match(line.strip())
        if match:
            highlight[FIELDS[match.group(1).lower()]] = match.group(2).strip()
    return highlight if highlight["titulo"] else None


def highlights_from(commits):
    highlights = []
    for commit in commits.split(COMMIT_SEPARATOR):
        highlight = highlight_from(commit)
        if highlight and all(item["titulo"] != highlight["titulo"] for item in highlights):
            highlights.append(highlight)
    return highlights[:MAX_NOTES]


def subjects_from(commits):
    subjects = (commit.strip().splitlines()[0].strip() for commit in commits.split(COMMIT_SEPARATOR) if commit.strip())
    return "\n".join(subject for subject in subjects if PREFIX.match(subject))


def history_from(current):
    if "historico" in current:
        return current["historico"]
    if "versao_app" in current:
        return [{"versao": current["versao_app"], "notas": current.get("notas", [])}]
    return []


def version_file(current, version, build, app_changed, commits, today=None):
    data = {"versao": version, "build": build, "versao_app": current.get("versao_app", version), "notas": current.get("notas", []),
            "historico": history_from(current)}
    if "novidades" in current:
        data["novidades"] = current["novidades"]
    if "loop" in current:
        data["loop"] = current["loop"]
    if app_changed:
        data["versao_app"] = version
        data["notas"] = notes_from(subjects_from(commits))
        data["novidades"] = highlights_from(commits)
        entry = {"versao": version, "notas": data["notas"], "novidades": data["novidades"], "data": (today or date.today()).isoformat()}
        data["historico"] = ([entry] + data["historico"])[:MAX_HISTORY]
    return data


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", type=int, required=True)
    parser.add_argument("--app-changed", choices=["true", "false"], required=True)
    parser.add_argument("--commits", default="")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    current = json.loads(args.out.read_text("utf-8")) if args.out.exists() else {}
    data = version_file(current, args.version, args.build, args.app_changed == "true", args.commits)
    args.out.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", "utf-8")


if __name__ == "__main__":
    main()
