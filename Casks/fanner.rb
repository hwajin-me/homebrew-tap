cask "fanner" do
  version "2.7.3"
  # Version and checksum are updated by the release workflow.
  sha256 "45ce6ff56fb0c7f3b7889d729092792c7a69349795ffac29b6a9f9693b503e59"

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
