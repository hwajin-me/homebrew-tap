cask "metrix" do
  version "1.0.2-37"
  sha256 "aa8aa1b8cbb791cb21730c79f6890b5379db4d6591c4ba56e8658c1e4ff9342b"

  url "https://github.com/hwajin-me/homebrew-tap/releases/download/metrix-v#{version}/Metrix-#{version}.zip"
  name "Metrix"
  desc "System metrics for macOS"
  homepage "https://github.com/hwajin-me/metrix"

  depends_on arch: :arm64
  depends_on macos: :tahoe

  preflight do
    raise Cask::CaskError, "Metrix requires macOS 26.5 or later." if MacOS.version < MacOSVersion.new("26.5")
  end

  app "Metrix.app"
end
