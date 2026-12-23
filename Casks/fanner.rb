cask "fanner" do
  version "2.7.2"
  # Version and checksum are updated by the release workflow.
  sha256 "aa781b643c796ccb90c18d35cafe24c18d3dc8b36a11917f4044d24a7fa7c4bf"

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
