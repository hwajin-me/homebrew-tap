cask "metrix" do
  version "1.0.3-20261217104033"
  sha256 "aa91cbed68ffbb975f1a0dc19920c1ae531de2581de8dd46fad02b40223cd815"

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
