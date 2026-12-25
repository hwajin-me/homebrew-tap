cask "metrix" do
  version "1.0.3-20261217104035"
  sha256 "6154ef18fd6a5c128d161d7ec5489741d7d58095de5541bb06a5e85ff80fd37c"

  url "https://github.com/hwajin-me/homebrew-tap/releases/download/metrix-v#{version}/Metrix-#{version}.zip"
  name "Metrix"
  desc "Matrix client for macOS"
  homepage "https://github.com/hwajin-me/metrix"

  depends_on arch: :arm64
  depends_on macos: :tahoe

  preflight do
    raise Cask::CaskError, "Metrix requires macOS 26.5 or later." if MacOS.version < MacOSVersion.new("26.5")
  end

  app "Metrix.app"
end
