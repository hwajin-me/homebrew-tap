"""Record a verified private release tag without copying release assets or notes."""
import json
import os
import re
import sys
from pathlib import Path

tag = sys.argv[1]
if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag):
    raise SystemExit("Expected a stable MeetingAssistant version tag")
path = Path(__file__).resolve().parents[1] / "updates/meetingassistant.json"
current = json.loads(path.read_text())["tag_name"]
if tuple(map(int, tag[1:].split("."))) < tuple(map(int, current[1:].split("."))):
    raise SystemExit("Private release version would decrease")

notes = os.environ.get("PRIVATE_NOTES", "").strip()
if not notes:
    raise SystemExit("A private release must include approved public update notes")
if re.search(r"https?://[^\s)]+/releases/download/", notes, flags=re.I):
    raise SystemExit("Private release notes include a download link")
directory = path.parents[1] / "release-notes" / "meetingassistant"
directory.mkdir(parents=True, exist_ok=True)
(directory / f"{tag[1:]}.md").write_text(f"# MeetingAssistant {tag[1:]}\n\n{notes}\n")
versions = sorted((file.stem for file in directory.glob("[0-9]*.md")),
                  key=lambda value: tuple(map(int, value.split("."))), reverse=True)
changelog = "# MeetingAssistant changelog\n\n" + "".join(
    f"- [{version}]({version}.md)\n" for version in versions
)
(directory / "CHANGELOG.md").write_text(changelog)
path.write_text(json.dumps({"tag_name": tag, "body": notes}, indent=2) + "\n")
