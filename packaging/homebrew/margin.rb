cask "margin" do
  version "0.1.1"
  sha256 "329d0d51d015c1baac0fdd49597f07442ce743463dd86e92605e0a7609c41ed6"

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
