cask "open-caffeine" do
  version "1.8.10"
  sha256 "fe57b14eeb9a89524c5bbb9065342a640492032b927f9a3f4ccfdfaecc5bf68a"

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
