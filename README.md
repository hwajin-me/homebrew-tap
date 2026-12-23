# Homebrew tap

Central distribution for Open Caffeine, Fanner, Mugshot, Metrix and VaultPass.

```sh
brew tap hwajin-me/tap
brew install --cask hwajin-me/tap/<app>
```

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

A source repository's **Update central Homebrew tap** workflow can request immediate import and metadata refresh. Set its `TAP_DISPATCH_TOKEN` Actions secret to a fine-grained token limited to `homebrew-tap` with Actions write permission. The central scheduled workflow also checks public source releases. Publish the signed assets with the stable source release using the filenames defined in `scripts/sync-release.py`.

MeetingAssistant's source workflow verifies the private release and dispatches only the version and release notes. Include only notes approved for the public changelog. The central workflow rejects download links in private release notes and never reads or uploads the private release files.
