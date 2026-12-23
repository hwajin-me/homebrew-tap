"""Install only provisioning profiles into this ephemeral CI runner."""
import pathlib
import plistlib
import shutil
import subprocess
import sys
import uuid
import zipfile

archive, destination = map(pathlib.Path, sys.argv[1:])
destination.mkdir(mode=0o700)
profile_dirs = [
    pathlib.Path.home() / "Library/MobileDevice/Provisioning Profiles",
    pathlib.Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles",
]
for directory in profile_dirs:
    directory.mkdir(parents=True, exist_ok=True)

with zipfile.ZipFile(archive) as source:
    for member in source.infolist():
        name = pathlib.PurePosixPath(member.filename).name
        extension = pathlib.Path(name).suffix
        if member.is_dir() or extension not in {".provisionprofile", ".mobileprovision"}:
            continue
        target = destination / name
        if target.exists() or member.file_size > 4_000_000:
            raise SystemExit("Duplicate or oversized provisioning profile")
        target.write_bytes(source.read(member))
        plist = subprocess.check_output(["security", "cms", "-D", "-i", str(target)])
        identifier = str(uuid.UUID(plistlib.loads(plist)["UUID"]))
        for directory in profile_dirs:
            shutil.copyfile(target, directory / f"{identifier}{extension}")

if not any(destination.iterdir()):
    raise SystemExit("No provisioning profiles found")
