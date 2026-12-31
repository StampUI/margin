cask "margin" do
  version "0.1.0"
  sha256 "d39c5dc85981dc69d7576b6b69f49713a76c762f430340b11d4124fdc51b307f"

  url "https://github.com/StampUI/margin/releases/download/v#{version}/Margin-#{version}.dmg"
  name "Margin"
  desc "Side panel behind the menu bar clock for tasks, meetings and AI work"
  homepage "https://margin.stampui.com"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :sonoma"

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
