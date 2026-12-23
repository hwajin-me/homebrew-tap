#!/usr/bin/env python3
"""Refresh one app from a published release in the central distribution repository."""
import hashlib
import html
import json
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path, PurePosixPath
import zipfile

ROOT = Path(__file__).resolve().parents[1]
REPO = "hwajin-me/homebrew-tap"
ASSETS = {
    "open-caffeine": "Open-Caffeine-{version}.zip",
    "fanner": "Fanner.dmg",
    "mugshot": "Mugshot.pkg",
    "metrix": "Metrix-{version}.zip",
    "vaultpass": "VaultPass-{version}.zip",
}
SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"


def gh(*args):
    return subprocess.check_output(["gh", *args, "--repo", REPO])


def public_tag(tag):
    app, separator, version = tag.rpartition("-v")
    if not separator or app not in ASSETS or not re.fullmatch(
        r"[0-9]+\.[0-9]+\.[0-9]+" + (r"-[0-9]+" if app == "metrix" else ""), version
    ):
        raise ValueError(f"Unsupported distribution tag: {tag}")
    return app, version


def release_notes(release):
    notes = (release.get("body") or "").strip()
    if not notes:
        raise ValueError("A published release must include update notes")
    return notes


def write_changelog(directory, app):
    versions = sorted(
        (file.stem for file in directory.glob("[0-9]*.md")),
        key=version_key, reverse=True
    )
    entries = "".join(f"- [{version}]({version}.md)\n" for version in versions)
    (directory / "CHANGELOG.md").write_text(f"# {app} changelog\n\n{entries}")


def assess_source_assets(app, directory, names):
    if sys.platform != "darwin":
        raise ValueError("Public source imports need a macOS runner to verify notarization")
    app_bundles = {
        "open-caffeine": "Open Caffeine.app",
        "metrix": "Metrix.app",
        "vaultpass": "VaultPass.app",
    }
    for name in names:
        asset = directory / name
        if asset.suffix == ".zip":
            extraction = directory / "verification"
            with zipfile.ZipFile(asset) as archive:
                entries = archive.infolist()
                symlinks = {PurePosixPath(entry.filename) for entry in entries
                            if (entry.external_attr >> 16) & 0o170000 == 0o120000}
                for entry in entries:
                    path = PurePosixPath(entry.filename)
                    if path.is_absolute() or ".." in path.parts or any(p in symlinks for p in path.parents):
                        raise ValueError("Unsafe path in release ZIP")
            subprocess.run(["ditto", "-x", "-k", str(asset), str(extraction)], check=True)
            asset = extraction / app_bundles[app]
            if not asset.is_dir() or asset.is_symlink():
                raise ValueError("Release ZIP does not contain the expected app bundle")
            subprocess.run(["codesign", "--verify", "--deep", "--strict", str(asset)], check=True)
            assessment = ["--type", "execute"]
        elif asset.suffix == ".dmg":
            subprocess.run(["codesign", "--verify", "--strict", str(asset)], check=True)
            assessment = ["--type", "open", "--context", "context:primary-signature"]
        elif asset.suffix == ".pkg":
            assessment = ["--type", "install"]
        else:
            continue
        subprocess.run(["xcrun", "stapler", "validate", "-q", str(asset)], check=True)
        subprocess.run(["spctl", "--assess", *assessment, str(asset)], check=True)


def import_public_release(tag):
    app, version = public_tag(tag)
    fields = "tagName,isDraft,isPrerelease,body,assets"
    source = f"hwajin-me/{app}"
    source_tag = "v" + version
    upstream = json.loads(subprocess.check_output([
        "gh", "release", "view", source_tag, "--repo", source, "--json", fields
    ]))
    if upstream["tagName"] != source_tag or upstream["isDraft"] or upstream["isPrerelease"]:
        raise ValueError("Source release must be published and stable")
    notes_text = release_notes(upstream)
    names = [ASSETS[app].format(version=version)]
    if app in {"open-caffeine", "mugshot"}:
        names.append("appcast.xml")
    if app == "mugshot":
        names.append("Mugshot.dmg")
    source_assets = {asset["name"]: asset for asset in upstream["assets"]}
    with tempfile.TemporaryDirectory() as staging:
        directory = Path(staging)
        for name in names:
            file = directory / name
            if name not in source_assets and app == "open-caffeine" and name == "appcast.xml":
                file.write_bytes(subprocess.check_output([
                    "gh", "api", f"repos/{source}/contents/appcast.xml?ref={source_tag}",
                    "-H", "Accept: application/vnd.github.raw+json"
                ]))
                continue
            subprocess.run(["gh", "release", "download", source_tag, "--repo", source,
                            "-p", name, "-D", staging], check=True)
            with file.open("rb") as payload:
                digest = "sha256:" + hashlib.file_digest(payload, "sha256").hexdigest()
            if digest != source_assets[name]["digest"]:
                raise ValueError(f"Source asset digest mismatch for {name}")

        assess_source_assets(app, directory, names)
        if "appcast.xml" in names:
            validated_appcast(app, version, source_assets, (directory / "appcast.xml").read_bytes())
        result = subprocess.run(["gh", "release", "view", tag, "--repo", REPO, "--json", fields],
                                capture_output=True)
        if result.returncode:
            notes = directory / "release-notes.md"
            notes.write_text(notes_text + "\n")
            gh("release", "create", tag, "--draft", "--latest=false", "--title",
               f"{app} {version}", "--notes-file", str(notes))
            central = {"isDraft": True, "assets": []}
        else:
            central = json.loads(result.stdout)
        assets = {asset["name"]: asset for asset in central["assets"]}
        for name in names:
            with (directory / name).open("rb") as payload:
                digest = "sha256:" + hashlib.file_digest(payload, "sha256").hexdigest()
            if name in assets:
                if name != "appcast.xml" and assets[name]["digest"] != digest:
                    raise ValueError(f"Central release contains a different {name}")
            elif central["isDraft"]:
                gh("release", "upload", tag, str(directory / name))
            else:
                raise ValueError(f"Published central release is missing {name}")
        if central["isDraft"]:
            gh("release", "edit", tag, "--draft=false", "--latest=false")
    sync(tag)


def version_key(value):
    return tuple(int(part) for part in re.split(r"[.-]", value))


def reconcile(enqueue=False):
    pages = json.loads(subprocess.check_output([
        "gh", "api", "--paginate", "--slurp", f"repos/{REPO}/releases?per_page=100"
    ]))
    latest = {}
    for page in pages:
        for release in page:
            if release["draft"] or release["prerelease"]:
                continue
            tag = release["tag_name"]
            app, _, version = tag.rpartition("-v")
            if app not in ASSETS or not re.fullmatch(
                r"[0-9]+\.[0-9]+\.[0-9]+" + (r"-[0-9]+" if app == "metrix" else ""), version
            ):
                continue
            if app not in latest or version_key(version) > latest[app][0]:
                latest[app] = (version_key(version), tag)
    for _, tag in latest.values():
        sync(tag)

    # Public repositories need no cross-repository secret for eventual delivery.
    for app in ASSETS:
        source_tag = subprocess.check_output([
            "gh", "api", f"repos/hwajin-me/{app}/releases/latest", "--jq", ".tag_name"
        ], text=True).strip()
        candidate = f"{app}-{source_tag}"
        try:
            _, version = public_tag(candidate)
        except ValueError:
            continue
        if app not in latest or version_key(version) > latest[app][0]:
            if enqueue:
                gh("workflow", "run", "release.yml", "-f", f"tag={candidate}", "-f", "import_source=true")
                break
            import_public_release(candidate)


def validated_appcast(app, version, assets, data):
    tag = f"{app}-v{version}"
    filename = ASSETS[app].format(version=version)
    feed = ET.fromstring(data)
    channel = feed.find("channel")
    valid = False
    for item in channel.findall("item"):
        enclosure = item.find("enclosure")
        if enclosure is None or enclosure.get("url", "").rsplit("/", 1)[-1] not in (
            filename, "Mugshot.dmg" if app == "mugshot" else filename
        ) or item.findtext(f"{SPARKLE}shortVersionString") != version:
            channel.remove(item)
            continue
        signed_name = enclosure.get("url").rsplit("/", 1)[-1]
        signed_asset = assets[signed_name]
        if (enclosure.get("length") != str(signed_asset["size"])
                or not enclosure.get(f"{SPARKLE}edSignature")):
            raise ValueError(f"Appcast does not match {signed_name}")
        enclosure.set("url", f"https://github.com/{REPO}/releases/download/{tag}/{signed_name}")
        valid = True
    if not valid:
        raise ValueError(f"No signed appcast item for {tag}")
    return feed


def sync(tag):
    app, version = public_tag(tag)
    release = json.loads(gh("release", "view", tag, "--json",
                            "tagName,isDraft,isPrerelease,body,assets,url"))
    if release["tagName"] != tag or release["isDraft"] or release["isPrerelease"]:
        raise ValueError(f"{tag} must be a published stable release")
    notes_text = release_notes(release)
    filename = ASSETS[app].format(version=version)
    assets = {asset["name"]: asset for asset in release["assets"]}
    asset = assets[filename]
    digest = asset["digest"]
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest or ""):
        raise ValueError(f"GitHub has no SHA-256 for {filename}")
    url = f"https://github.com/{REPO}/releases/download/{tag}/{filename}"
    if asset["url"] != url:
        raise ValueError(f"Unexpected download URL: {asset['url']}")
    cask = ROOT / "Casks" / f"{app}.rb"
    source = cask.read_text()
    current = re.search(r'^  version "([0-9.-]+)"$', source, flags=re.M)
    if current is None:
        raise ValueError(f"Missing version in {cask}")
    if version_key(version) < version_key(current[1]):
        raise ValueError(f"{tag} would downgrade {app} from {current[1]}")
    for key, value in (("version", version), ("sha256", digest.split(":")[1])):
        source, count = re.subn(rf'^  {key} "[^"]+"$', f'  {key} "{value}"', source, flags=re.M)
        if count != 1:
            raise ValueError(f"Expected one {key} in {cask}")
    metadata = {
        "tag_name": f"v{version}", "name": tag, "html_url": release["url"],
        "body": notes_text, "draft": False, "prerelease": False,
        "assets": [{"name": filename, "size": asset["size"],
                    "browser_download_url": url, "digest": digest}],
    }
    feed = None
    if app in {"open-caffeine", "mugshot"}:
        feed = validated_appcast(app, version, assets, gh(
            "release", "download", tag, "-p", "appcast.xml", "-O", "-"
        ))
        for item in feed.findall("./channel/item"):
            description = item.find("description")
            if description is None:
                description = ET.SubElement(item, "description")
            description.text = f"<pre>{html.escape(notes_text)}</pre>"
    cask.write_text(source)
    (ROOT / "updates" / f"{app}.json").write_text(json.dumps(metadata, indent=2) + "\n")
    notes = ROOT / "release-notes" / app
    notes.mkdir(exist_ok=True)
    (notes / f"{version}.md").write_text(f"# {tag}\n\n{notes_text}\n")
    write_changelog(notes, app)
    if feed is not None:
        ET.register_namespace("sparkle", SPARKLE[1:-1])
        ET.ElementTree(feed).write(ROOT / "updates" / f"{app}.xml",
                                   encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    if sys.argv[1] == "--reconcile":
        reconcile(enqueue="--enqueue" in sys.argv[2:])
    elif sys.argv[1] == "--import":
        import_public_release(sys.argv[2])
    else:
        sync(sys.argv[1])
