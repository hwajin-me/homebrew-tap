cask "metrix" do
  version "1.0.3-20261217104036"
  sha256 "6dc76c6816e7d0c0c93626d4af00a03e3b4ac7ab3bbd240b0e625334e7bf9c90"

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
