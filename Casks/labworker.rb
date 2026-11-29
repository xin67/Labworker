cask "labworker" do
  version "20261129"
  sha256 "43fa2087bea29757b9d942a9e10e6e20e681dee1ff05f9323d246ec08d0a8d41"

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
