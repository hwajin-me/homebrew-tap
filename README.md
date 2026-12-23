# Homebrew tap

Central distribution for Open Caffeine, Fanner, Mugshot, Metrix and VaultPass.

```sh
brew tap hwajin-me/tap
brew install --cask hwajin-me/tap/<app>
```

Release tags use `<app>-v<version>`. Upload the signed distribution asset and, for Open Caffeine and Mugshot, the corresponding signed Sparkle appcast. Mugshot also requires its signed DMG for Sparkle. Write the release notes in the central GitHub release, then publish it. The release workflow updates the cask checksum, app update feed and versioned notes. If publication was automated with a GitHub Actions token, dispatch **Sync distribution metadata** explicitly with the published tag.

MeetingAssistant is distributed privately. Only its version is tracked in `updates/meetingassistant.json`.
