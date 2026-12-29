cask "metrix" do
  version "1.0.3-20261217104050"
  sha256 "278d734cfca142ec8c0e029079b495933072c8e5a3975f45ad3148178f0f03b6"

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
