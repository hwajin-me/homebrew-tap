# Homebrew tap

Central distribution for Open Caffeine, Fanner, Mugshot, Metrix and VaultPass.

```sh
brew tap hwajin-me/tap
brew trust --cask hwajin-me/tap/mugshot
brew install --cask hwajin-me/tap/mugshot
```

Replace `mugshot` with the desired cask token. Older Homebrew versions may omit the trust step.

### Repair a legacy Mugshot tap

If Homebrew reports a missing `Casks/mugshot.rb`, check the installed tap first.

```sh
git -C "$(brew --repository hwajin-me/tap)" remote get-url origin
```

If it points to `hwajin-me/mugshot.git`, the old checkout occupies the central tap name. Back it up and install the central tap in its place. This preserves installed apps.

```sh
(
  set -e
  tap="$(brew --repository hwajin-me/tap)"
  test "$(git -C "$tap" remote get-url origin)" = https://github.com/hwajin-me/mugshot.git
  backup="$(mktemp -d "$HOME/.brew-tap-backup.XXXXXXXX")"
  echo "Backup directory $backup"
  git clone https://github.com/hwajin-me/homebrew-tap.git "$backup/central"
  test -f "$backup/central/Casks/mugshot.rb"
  mv "$tap" "$backup/legacy"
  mv "$backup/central" "$tap" || { mv "$backup/legacy" "$tap"; exit 1; }
  brew trust --cask hwajin-me/tap/mugshot
  brew info --cask hwajin-me/tap/mugshot
)
```

For legacy Fanner and Open Caffeine installations, use the corresponding `--cask` names under `hwajin-me/tap`. A legacy migration warning may incorrectly suggest `--formula` when the checkout lacks the cask files.

Release tags use `<app>-v<version>`. Upload the signed distribution asset and, for Open Caffeine and Mugshot, the corresponding signed Sparkle appcast. Mugshot also requires its signed DMG for Sparkle. Include update notes in the GitHub release body before publishing. Releases without notes fail validation. The release workflow updates the cask checksum, app update feed and versioned notes. If publication was automated with a GitHub Actions token, dispatch **Sync distribution metadata** explicitly with the published tag.

## Changelogs

| App | Release history |
| --- | --- |
| Open Caffeine | [Changelog](release-notes/open-caffeine/CHANGELOG.md) |
| Fanner | [Changelog](release-notes/fanner/CHANGELOG.md) |
| Mugshot | [Changelog](release-notes/mugshot/CHANGELOG.md) |
| Metrix | [Changelog](release-notes/metrix/CHANGELOG.md) |
| VaultPass | [Changelog](release-notes/vaultpass/CHANGELOG.md) |
| MeetingAssistant | [Changelog](release-notes/meetingassistant/CHANGELOG.md) |

MeetingAssistant downloads remain private. The central manifest at `updates/meetingassistant.json` contains the published version and public update notes.

A source repository's **Update central Homebrew tap** workflow can request immediate import and metadata refresh. Set its `TAP_DISPATCH_TOKEN` Actions secret to a fine-grained token limited to `homebrew-tap` with Actions write permission. The central scheduled workflow also checks public source releases. Before importing an app or installer, a macOS runner verifies its notarization ticket and Gatekeeper assessment. Publish the signed assets with the stable source release using the filenames defined in `scripts/sync-release.py`.

MeetingAssistant's source workflow verifies the private release and dispatches only the version and release notes. Include only notes approved for the public changelog. The central workflow rejects download links in private release notes and never reads or uploads the private release files.

## Build and notarize a tagged version

Commit the version and a nonempty `release-notes/v<version>.md` in the app's source repository, then push the matching stable tag. All six repositories run a pinned revision of the shared macOS release workflow. The tag must point to a commit reachable from the source repository’s main branch. Metrix uses `v<version>-<signed Mac build>`; reserve the same build in `MAC_BUILD_BASE` and `BUILD_NUMBER` before tagging. The release stays in its source repository and dispatches the central import. MeetingAssistant dispatches the version and approved update notes only.

Set these Actions secrets in each **source repository**. Values described as base64 are the encoded file bytes.

| Secret | Value |
| --- | --- |
| `APPLE_TEAM_ID` | Apple Developer team ID |
| `APPLE_APPLICATION_P12`, `APPLE_APPLICATION_P12_PASSWORD` | Developer ID Application certificate and private key exported as a base64 P12, and its export password |
| `ASC_PRIVATE_KEY`, `ASC_KEY_ID`, `ASC_ISSUER_ID` | Base64 App Store Connect team API key P8, key ID, and issuer ID. The key must be authorized for notarization and any Xcode provisioning the app needs. |
| `TAP_DISPATCH_TOKEN` | Fine-grained GitHub token scoped to this tap with **Actions: Write** |
| `APPLE_SPARKLE_PRIVATE_KEY` | For Open Caffeine, Mugshot, and MeetingAssistant, the base64 export of the **existing** Sparkle private key. The workflow verifies the signature with the public key in the signed bundle. |
| `APPLE_INSTALLER_P12`, `APPLE_INSTALLER_P12_PASSWORD` | Mugshot's Developer ID Installer P12 and its export password |
| `APPLE_PROFILES_ZIP` | Base64 ZIP of the Apple provisioning profiles for Metrix, MeetingAssistant, Mugshot, and VaultPass |

Use `mugshot.provisionprofile` for Mugshot's Developer ID profile. VaultPass expects `app.provisionprofile`, `ext.provisionprofile`, and `safari.provisionprofile`. Metrix and MeetingAssistant install profiles by UUID for Xcode. Keep all private keys and certificate exports outside Git. The hosted runner uses a temporary keychain and deletes its signing material after the job.

A tag starts a signing job. To retry a failed signing job, use **Publish notarized macOS release** and select the existing tag. If GitHub already published the source release and only propagation failed, rerun **Update central Homebrew tap** for that tag.

## Internal TestFlight CI

Metrix and VaultPass also run a separate macOS and iOS TestFlight workflow on stable version tags. The runner uploads **Internal Only** builds, waits for App Store Connect to process them, copies `release-notes/<tag>.md` into **What to Test**, and associates the build with the configured internal tester group. Retrying resumes an existing internal build without uploading it again.

Set these additional source-repository Actions secrets:

| Secret | Value |
| --- | --- |
| `TESTFLIGHT_DISTRIBUTION_P12`, `TESTFLIGHT_DISTRIBUTION_PASSWORD` | Apple Distribution certificate and key as a base64 P12, and its export password |
| `TESTFLIGHT_MAC_INSTALLER_P12`, `TESTFLIGHT_MAC_INSTALLER_PASSWORD` | Mac App Store Installer Distribution certificate and key when required by the Mac export |
| `TESTFLIGHT_PROFILES_ZIP` | Optional base64 ZIP of App Store provisioning profiles when Xcode cannot download them automatically |
| `TESTFLIGHT_ASC_PRIVATE_KEY`, `TESTFLIGHT_ASC_KEY_ID`, `TESTFLIGHT_ASC_ISSUER_ID` | Base64 App Store Connect team API key P8 and its key and issuer IDs. Grant access to upload builds and manage internal TestFlight. |

Set Actions variables `TESTFLIGHT_APP_ID` and `TESTFLIGHT_INTERNAL_GROUP_ID` to the App Store Connect app and internal group IDs. For separate platform records, set `TESTFLIGHT_MAC_APP_ID`, `TESTFLIGHT_IOS_APP_ID`, `TESTFLIGHT_MAC_GROUP_ID`, and `TESTFLIGHT_IOS_GROUP_ID` instead. `TESTFLIGHT_NOTES_LOCALE` defaults to `en-US`. TestFlight has its own signing credentials and workflow; a TestFlight failure leaves Developer ID distribution independent.
