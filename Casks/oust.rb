cask "oust" do
  # Filled in by scripts/update-cask.sh once a release is published.
  version "0.3.0"
  sha256 "cc2575f124b24cec7d7520ce0f32e536909036e63aea9ece48d79f6a2096bfc2"

  url "https://github.com/dbarobin/oust/releases/download/v#{version}/Oust-#{version}.dmg"
  name "Oust"
  desc "Uninstaller that also finds what apps leave behind"
  homepage "https://github.com/dbarobin/oust"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sonoma

  app "Oust.app"

  uninstall quit: "io.github.dbarobin.oust"

  zap trash: [
    "~/Library/Caches/io.github.dbarobin.oust",
    "~/Library/HTTPStorages/io.github.dbarobin.oust",
    "~/Library/Preferences/io.github.dbarobin.oust.plist",
  ]

  caveats <<~EOS
    Oust is not notarized by Apple. If macOS blocks the first launch, open
    System Settings > Privacy & Security and choose "Open Anyway".
  EOS
end
