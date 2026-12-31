cask "oust" do
  # Filled in by scripts/update-cask.sh once a release is published.
  version "0.4.0"
  sha256 "ebfdabff601933246c9a80e5e616f72d12d7aa40254887d338ccd4c8909311bc"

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
