# typed: strict
# frozen_string_literal: true

cask "mugshot" do
  version "2.0.7"
  sha256 "acc7670a941da9e25bdece2b402432b80ee23a1f5d8052c714ade40e3a1462f9"

  url "https://github.com/hwajin-me/homebrew-tap/releases/download/mugshot-v#{version}/Mugshot.pkg"
  name "Mugshot"
  desc "Face recognition for sudo, administrator dialogs and the lock screen"
  homepage "https://github.com/hwajin-me/mugshot"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  pkg "Mugshot.pkg"

  # System components first (authorization rules, PAM module, guard), with the app's own
  # uninstaller, so sudo and administrator prompts are back to stock before files go. Not
  # --all: Homebrew runs this for an upgrade too, which must keep the enrolled face, the
  # stored password and the permissions.
  uninstall early_script: {
              executable:   "/Applications/Mugshot.app/Contents/MacOS/mugshotctl",
              args:         ["uninstall"],
              sudo:         true,
              must_succeed: true,
            },
            launchctl:    "us.myong.mugshot.guard",
            signal:       ["TERM", "us.myong.mugshot"],
            pkgutil:      "us.myong.mugshot.app",
            delete:       "/Applications/Mugshot.app"

  zap trash: [
    "~/Library/Application Support/faceid",
    "~/Library/Preferences/us.myong.mugshot.plist",
  ]

  caveats <<~EOS
    Open Mugshot once to enroll your face. Touch ID and your password keep working:
    Face ID only replaces them when it recognises you.

    To also erase the stored login password and your faces, use "Uninstall Mugshot..." in
    the app before you uninstall the cask.
  EOS
end
