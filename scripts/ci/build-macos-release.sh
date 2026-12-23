#!/bin/bash
set -euo pipefail
shopt -s nullglob
app=${GITHUB_REPOSITORY#hwajin-me/}
version=${RELEASE_TAG#v}
assets="$RUNNER_TEMP/release-assets"
automation="$GITHUB_WORKSPACE/automation/scripts/ci"
mkdir -p "$assets"

read_project_version() {
  awk -F'"' '/MARKETING_VERSION:/ {print $2; exit}' project.yml
}

verify_sparkle() {
  local bundle="$1" archive="$2" feed="$3" key signature
  key=$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$bundle/Contents/Info.plist")
  signature=$(python3 - "$feed" "$version" "$archive" <<'PY'
from pathlib import Path
import sys
import xml.etree.ElementTree as ET
feed, version, archive = sys.argv[1:]
ns = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
for item in ET.parse(feed).findall("./channel/item"):
    enclosure = item.find("enclosure")
    if (item.findtext(ns + "shortVersionString") == version and enclosure is not None
            and enclosure.get("url", "").endswith("/" + Path(archive).name)
            and enclosure.get("length") == str(Path(archive).stat().st_size)):
        print(enclosure.attrib[ns + "edSignature"])
        break
else:
    raise SystemExit("Appcast does not describe the release archive")
PY
)
  swift "$automation/verify-sparkle.swift" "$archive" "$key" "$signature"
}

case "$app" in
  open-caffeine)
    [[ "$(read_project_version)" == "$version" ]]
    Scripts/release.sh
    archive="dist/Open-Caffeine-$version.zip"
    ditto -x -k "$archive" "$RUNNER_TEMP/open-caffeine-verification"
    verify_sparkle "$RUNNER_TEMP/open-caffeine-verification/Open Caffeine.app" "$archive" appcast.xml
    cp "$archive" appcast.xml "$assets/"
    ;;
  fanner)
    tagged_version=$(awk '$1 == "MARKETING_VERSION" {print $3}' Config/Version.xcconfig)
    build=$(awk '$1 == "CURRENT_PROJECT_VERSION" {print $3}' Config/Version.xcconfig)
    [[ "$tagged_version" == "$version" && "$build" =~ ^[1-9][0-9]*$ ]]
    scripts/test.sh
    VERSION="$version" BUILD_NUMBER="$build" scripts/notarize.sh
    cp Fanner.dmg "$assets/"
    ;;
  mugshot)
    previous="$RUNNER_TEMP/mugshot-previous.xml"
    if gh release download --repo "$GITHUB_REPOSITORY" --pattern appcast.xml --output "$previous"; then
      build=$(python3 - "$previous" <<'PY'
import sys
import xml.etree.ElementTree as ET
ns = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
print(max(int(node.text) for node in ET.parse(sys.argv[1]).iter(ns + "version")) + 1)
PY
)
    else
      [[ "$(gh release list --repo "$GITHUB_REPOSITORY" --exclude-drafts --json tagName --jq length)" == 0 ]]
      build=1
    fi
    [[ -s "$MUGSHOT_PROFILE" ]]
    MARKETING_VERSION="$version" BUILD_VERSION="$build" scripts/build-release.sh
    swift scripts/verify-release.swift "$version" "$build"
    sparkle_stage="$RUNNER_TEMP/mugshot-sparkle"
    mkdir "$sparkle_stage"
    cp dist/Mugshot.dmg "$sparkle_stage/"
    vendor/sparkle/bin/generate_appcast --ed-key-file "$SPARKLE_PRIVATE_KEY_FILE" \
      --download-url-prefix "https://github.com/$GITHUB_REPOSITORY/releases/download/$RELEASE_TAG/" \
      -o "$assets/appcast.xml" "$sparkle_stage"
    verify_sparkle dist/Mugshot.app dist/Mugshot.dmg "$assets/appcast.xml"
    cp dist/Mugshot.dmg dist/Mugshot.pkg dist/release-manifest.json "$assets/"
    ;;
  metrix)
    marketing=${version%-*}
    build=${version##*-}
    [[ "$(tr -d '[:space:]' < VERSION)" == "$marketing" ]]
    read -r reserved_build reserved_version sequence < MAC_BUILD_BASE
    [[ "$reserved_build" == "$build" && "$reserved_version" == "$marketing" ]]
    BUILD_NUMBER="$sequence" scripts/release.sh mac --archive-only
    archive=".release/$marketing-$sequence/mac.xcarchive"
    options="$RUNNER_TEMP/metrix-developer-id.plist"
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
      '<plist version="1.0"><dict><key>method</key><string>developer-id</string>' \
      '<key>signingStyle</key><string>automatic</string>' \
      "<key>teamID</key><string>$DEVELOPMENT_TEAM</string></dict></plist>" > "$options"
    xcodebuild -exportArchive -archivePath "$archive" -exportPath "$RUNNER_TEMP/metrix-export" \
      -exportOptionsPlist "$options" -allowProvisioningUpdates -authenticationKeyPath "$ASC_KEY_PATH" \
      -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
    bundle="$RUNNER_TEMP/metrix-export/Metrix.app"
    [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$bundle/Contents/Info.plist")" == "$build" ]]
    codesign --verify --deep --strict "$bundle"
    ditto -c -k --keepParent "$bundle" "$RUNNER_TEMP/metrix-notary.zip"
    xcrun notarytool submit "$RUNNER_TEMP/metrix-notary.zip" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$bundle"
    xcrun stapler validate "$bundle"
    spctl --assess --type execute "$bundle"
    ditto -c -k --keepParent "$bundle" "$assets/Metrix-$version.zip"
    ;;
  meetingassistant)
    [[ "$(read_project_version)" == "$version" ]]
    mkdir -p dist
    cp "release-notes/$RELEASE_TAG.md" "dist/release-notes-$version.md"
    MEETINGASSISTANT_NOTARIZE=1 scripts/release.sh
    verify_sparkle build/export/MeetingAssistant.app "dist/MeetingAssistant-$version.dmg" dist/appcast.xml
    cp "dist/MeetingAssistant-$version.dmg" dist/appcast.xml "$assets/"
    ;;
  vaultpass)
    tagged_version=$(sed -nE 's/.*MARKETING_VERSION = ([^;]+);/\1/p' VaultPass/VaultPass.xcodeproj/project.pbxproj | sort -u)
    [[ "$tagged_version" == "$version" ]]
    Scripts/release.sh
    cp "dist/VaultPass-$version.zip" dist/update.json "$assets/"
    ;;
  *)
    echo "Unsupported release repository" >&2
    exit 1
    ;;
esac

(cd "$assets" && shasum -a 256 * > "$RUNNER_TEMP/release-sha256sums")
cp "$RUNNER_TEMP/release-sha256sums" "$assets/SHA256SUMS"
