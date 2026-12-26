cask "fanner" do
  version "2.7.4"
  # Version and checksum are updated by the release workflow.
  sha256 "164d19a7f86db7750ee677ff4538619fd4438c65f0320ee4490af116ac11325d"

  url "https://github.com/hwajin-me/homebrew-tap/releases/download/fanner-v#{version}/Fanner.dmg"
  name "Fanner"
  desc "Fan monitoring and control with curves and profiles"
  homepage "https://github.com/hwajin-me/fanner"

  auto_updates true
  depends_on macos: :ventura

  app "Fanner.app"

  uninstall quit: "us.myong.Fanner"

  zap delete: "/Library/PrivilegedHelperTools/us.myong.Fanner.smc-helper.*",
      trash:  [
        "~/Library/Preferences/us.myong.Fanner.plist",
        "~/Library/Saved Application State/us.myong.Fanner.savedState",
      ]
end
