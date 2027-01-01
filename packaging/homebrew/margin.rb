cask "margin" do
  version "0.2.0"
  sha256 "4b439924b31b88467c6e90ddc2ff09cd2753326014d15531881f1ea6d5bc5a65"

  url "https://github.com/StampUI/margin/releases/download/v#{version}/Margin-#{version}.dmg"
  name "Margin"
  desc "Side panel behind the menu bar clock for tasks, meetings and AI work"
  homepage "https://margin.stampui.com"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: :sonoma

  app "Margin.app"

  uninstall quit: "com.stampui.margin"

  zap trash: [
    "~/Library/Application Support/Margin",
    "~/Library/Caches/com.stampui.margin",
    "~/Library/HTTPStorages/com.stampui.margin",
    "~/Library/Preferences/com.stampui.margin.plist",
    "~/Library/Saved Application State/com.stampui.margin.savedState",
  ]
end
