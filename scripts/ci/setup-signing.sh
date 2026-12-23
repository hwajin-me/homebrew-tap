#!/bin/bash
set -euo pipefail
umask 077

app=${GITHUB_REPOSITORY#hwajin-me/}
mode=${SIGNING_MODE:-notarization}
[[ "$mode" == notarization || "$mode" == app-store ]]
sign_dir="$RUNNER_TEMP/tap-signing"
mkdir -p "$sign_dir"
keychain="$sign_dir/release.keychain-db"
keychain_password=$(openssl rand -hex 24)
echo "::add-mask::$keychain_password"

decode() {
  printf '%s' "$1" | /usr/bin/base64 -D > "$2"
}

: "${APPLE_TEAM_ID:?Configure APPLE_TEAM_ID}"
: "${APPLE_APPLICATION_P12:?Configure APPLE_APPLICATION_P12}"
: "${APPLE_APPLICATION_P12_PASSWORD:?Configure APPLE_APPLICATION_P12_PASSWORD}"
: "${ASC_PRIVATE_KEY:?Configure ASC_PRIVATE_KEY}"
: "${ASC_KEY_ID:?Configure ASC_KEY_ID}"
: "${ASC_ISSUER_ID:?Configure ASC_ISSUER_ID}"
[[ "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]

security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 7200 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security list-keychains -d user -s "$keychain" "$HOME/Library/Keychains/login.keychain-db"
security default-keychain -d user -s "$keychain"

decode "$APPLE_APPLICATION_P12" "$sign_dir/application.p12"
security import "$sign_dir/application.p12" -k "$keychain" -P "$APPLE_APPLICATION_P12_PASSWORD" \
  -T /usr/bin/codesign -T /usr/bin/xcodebuild >/dev/null
if [[ "$mode" == notarization && "$app" == mugshot ]] || [[ "$mode" == app-store && -n "${APPLE_INSTALLER_P12:-}" ]]; then
  : "${APPLE_INSTALLER_P12:?Configure APPLE_INSTALLER_P12 for Mugshot}"
  : "${APPLE_INSTALLER_P12_PASSWORD:?Configure APPLE_INSTALLER_P12_PASSWORD for Mugshot}"
  decode "$APPLE_INSTALLER_P12" "$sign_dir/installer.p12"
  security import "$sign_dir/installer.p12" -k "$keychain" -P "$APPLE_INSTALLER_P12_PASSWORD" \
    -T /usr/bin/productbuild -T /usr/bin/productsign >/dev/null
fi
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$keychain_password" "$keychain" >/dev/null

if [[ "$mode" == app-store ]]; then
  identity_type='Apple Distribution|3rd Party Mac Developer Application'
else
  identity_type='Developer ID Application'
fi
identity=$(security find-identity -v -p codesigning "$keychain" | awk -v team="($APPLE_TEAM_ID)" -v type="$identity_type"     '$0 ~ type && index($0, team) && !identity { identity = $2 } END { print identity }')
[[ "$identity" =~ ^[0-9A-Fa-f]{40}$ ]] || { echo "Missing release signing identity for the configured team and distribution method" >&2; exit 1; }

api_key="$sign_dir/AuthKey_$ASC_KEY_ID.p8"
decode "$ASC_PRIVATE_KEY" "$api_key"
if [[ "$mode" == notarization ]]; then
xcrun notarytool store-credentials release-ci --key "$api_key" --key-id "$ASC_KEY_ID" \
  --issuer "$ASC_ISSUER_ID" --keychain "$keychain" --validate >/dev/null

case "$app" in
  open-caffeine|meetingassistant|mugshot)
    : "${APPLE_SPARKLE_PRIVATE_KEY:?Configure the existing Sparkle signing key}"
    decode "$APPLE_SPARKLE_PRIVATE_KEY" "$sign_dir/sparkle-key"
    echo "SPARKLE_PRIVATE_KEY_FILE=$sign_dir/sparkle-key" >> "$GITHUB_ENV"
    ;;
esac

case "$app" in
  meetingassistant|metrix|mugshot|vaultpass)
    : "${APPLE_PROFILES_ZIP:?Configure APPLE_PROFILES_ZIP}"
    decode "$APPLE_PROFILES_ZIP" "$sign_dir/profiles.zip"
    python3 "$GITHUB_WORKSPACE/automation/scripts/ci/install-profiles.py" "$sign_dir/profiles.zip" "$sign_dir/profiles"
    ;;
esac
elif [[ -n "${APPLE_PROFILES_ZIP:-}" ]]; then
  decode "$APPLE_PROFILES_ZIP" "$sign_dir/profiles.zip"
  python3 "$GITHUB_WORKSPACE/automation/scripts/ci/install-profiles.py" "$sign_dir/profiles.zip" "$sign_dir/profiles"
fi

{
  echo "TEAM_ID=$APPLE_TEAM_ID"
  echo "DEVELOPMENT_TEAM=$APPLE_TEAM_ID"
  echo "MEETINGASSISTANT_TEAM_ID=$APPLE_TEAM_ID"
  echo "SIGN_IDENTITY=$identity"
  echo "SIGNING_IDENTITY=$identity"
  echo "DEV_ID=$identity"
  echo "NOTARY_PROFILE=release-ci"
  echo "MEETINGASSISTANT_NOTARY_PROFILE=release-ci"
  echo "PROFILE_DIR=$sign_dir/profiles"
  echo "MUGSHOT_PROFILE=$sign_dir/profiles/mugshot.provisionprofile"
  echo "ASC_KEY_PATH=$api_key"
  echo "ASC_KEY_ID=$ASC_KEY_ID"
  echo "ASC_ISSUER_ID=$ASC_ISSUER_ID"
} >> "$GITHUB_ENV"
