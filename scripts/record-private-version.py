"""Record a verified private release tag without copying release assets or notes."""
import json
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
path.write_text(json.dumps({"tag_name": tag}, indent=2) + "\n")
