cask "open-caffeine" do
  version "1.8.9"
  sha256 "28d92ee64dc7c51ba9945009e6dc6bb23fef812605f6f3295c848cd493a7da5f"

  url "https://github.com/hwajin-me/homebrew-tap/releases/download/open-caffeine-v#{version}/Open-Caffeine-#{version}.zip"
  name "Open Caffeine"
  desc "Menu bar app that prevents sleep"
  homepage "https://github.com/hwajin-me/open-caffeine"

  auto_updates true
  depends_on macos: :tahoe

  app "Open Caffeine.app"

  # Homebrew runs this on upgrade and reinstall too, where the app keeps the lid
  # helper's approval; it finds out by itself (see CommandLineMode.swift). The shell is
  # there because a missing script, if the app was deleted by hand, is an error.
  uninstall quit:   "com.opencaffeine.OpenCaffeine",
            script: {
              executable: "/bin/sh",
              args:       ["-c", '[ ! -x "$0" ] || exec "$0" --remove-system-items --if-uninstalling',
                           "#{appdir}/Open Caffeine.app/Contents/MacOS/Open Caffeine"],
            }

  zap script: {
        executable: "/bin/sh",
        args:       ["-c", '[ ! -x "$0" ] || exec "$0" --remove-everything',
                     "#{appdir}/Open Caffeine.app/Contents/MacOS/Open Caffeine"],
      },
      trash:  [
        "~/Library/Application Support/com.opencaffeine.OpenCaffeine",
        "~/Library/Caches/com.opencaffeine.OpenCaffeine",
        "~/Library/HTTPStorages/com.opencaffeine.OpenCaffeine",
        "~/Library/HTTPStorages/com.opencaffeine.OpenCaffeine.binarycookies",
        "~/Library/Preferences/com.opencaffeine.OpenCaffeine.plist",
        "~/Library/Saved Application State/com.opencaffeine.OpenCaffeine.savedState",
      ]
end
