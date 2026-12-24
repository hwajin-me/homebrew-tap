cask "vaultpass" do
  version "1.0.16"
  sha256 "4db25fbac5307db1ef337579772378f9bc9452a827421d8fd77334ff52345fc7"

  url "https://github.com/hwajin-me/homebrew-tap/releases/download/vaultpass-v#{version}/VaultPass-#{version}.zip"
  name "VaultPass"
  desc "Native client for Vaultwarden and self-hosted Bitwarden"
  homepage "https://github.com/hwajin-me/vaultpass"

  depends_on arch: :arm64
  depends_on macos: :tahoe

  app "VaultPass.app"

  uninstall quit: "us.myong.vaultpass"

  zap trash: [
    "~/Library/Application Scripts/us.myong.vaultpass",
    "~/Library/Application Scripts/us.myong.vaultpass.credential-provider",
    "~/Library/Application Scripts/us.myong.vaultpass.safari",
    "~/Library/Containers/us.myong.vaultpass",
    "~/Library/Containers/us.myong.vaultpass.credential-provider",
    "~/Library/Containers/us.myong.vaultpass.safari",
    "~/Library/Group Containers/group.us.myong.vaultpass",
  ]
end
