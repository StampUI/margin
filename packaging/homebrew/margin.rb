cask "margin" do
  version "0.1.2"
  sha256 "30216b157cb8eadacb4b630671799bb7f26c9ae014f37dbd1f0c99fd8e3e9022"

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
