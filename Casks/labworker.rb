cask "labworker" do
  version "20261216"
  sha256 "746100fe3b61ff26c9a542f5759de6c079791c230d810c91d463848d7f86cc2a"

  url "https://github.com/xin67/Labworker/releases/download/v#{version}/Labworker-#{version}.dmg",
      verified: "github.com/xin67/Labworker/"
  name "Labworker"
  desc "Offline-first macOS molecular cloning, CRISPR, and gel electrophoresis workstation"
  homepage "https://github.com/xin67/Labworker"

  depends_on macos: ">= :sonoma"

  app "Labworker.app"

  postflight do
    # Remove macOS Gatekeeper quarantine attribute for ad-hoc signed community releases
    system_command "/usr/bin/xattr",
                   args: ["-dr", "com.apple.quarantine", "#{appdir}/Labworker.app"],
                   must_succeed: false
  end

  uninstall quit: "com.labworker.mac"

  zap trash: [
    "~/Library/Application Support/Labworker",
    "~/Library/Application Support/CloneStudio",
    "~/Library/Preferences/com.labworker.mac.plist",
    "~/Library/Caches/com.labworker.mac",
  ]
end
