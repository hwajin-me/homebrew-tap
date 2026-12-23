#!/bin/bash
set -euo pipefail

platform=$1
app=${GITHUB_REPOSITORY#hwajin-me/}
version=${RELEASE_TAG#v}
notes="release-notes/$RELEASE_TAG.md"

case "$platform" in
  ios) export ASC_PLATFORM=IOS ;;
  macos) export ASC_PLATFORM=MAC_OS ;;
  *) exit 1 ;;
esac

case "$app" in
  metrix)
    marketing=${version%-*}
    mac_build=${version##*-}
    read -r reserved_build reserved_version sequence < MAC_BUILD_BASE
    [[ "$(tr -d '[:space:]' < VERSION)" == "$marketing" ]]
    [[ "$reserved_version" == "$marketing" && "$reserved_build" == "$mac_build" ]]
    export ASC_BUNDLE_ID=us.myong.metrix
    export ASC_VERSION="$marketing"
    if [[ "$platform" == macos ]]; then
      target=mac
      export ASC_BUILD_NUMBER="$mac_build"
    else
      target=ios
      export ASC_BUILD_NUMBER="$sequence"
    fi
    ;;
  vaultpass)
    project=VaultPass/VaultPass.xcodeproj/project.pbxproj
    marketing=$(sed -nE 's/.*MARKETING_VERSION = ([^;]+);/\1/p' "$project" | sort -u)
    build=$(sed -nE 's/.*CURRENT_PROJECT_VERSION = ([^;]+);/\1/p' "$project" | sort -u)
    [[ "$marketing" == "$version" && "$build" =~ ^[1-9][0-9]*$ ]]
    export ASC_BUNDLE_ID=us.myong.vaultpass
    export ASC_VERSION="$marketing"
    export ASC_BUILD_NUMBER="$build"
    ;;
  *) exit 1 ;;
esac

automation="$GITHUB_WORKSPACE/automation/scripts/ci"
export ASC_TOKEN_TOOL="$RUNNER_TEMP/asc-token"
swiftc "$automation/asc-token.swift" -o "$ASC_TOKEN_TOOL"
already_uploaded=$(python3 "$automation/testflight.py" check "$notes")
if [[ "$already_uploaded" == false ]]; then
  if [[ "$app" == metrix ]]; then
    BUILD_NUMBER="$sequence" scripts/release.sh "$target" --internal
  else
    UPLOAD=1 SUBMITTABLE=0 Scripts/appstore-archive.sh "$platform"
  fi
fi
python3 "$automation/testflight.py" distribute "$notes"
