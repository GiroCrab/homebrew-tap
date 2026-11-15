cask "girocrab" do
  version "0.7.0"
  sha256 "937d24cd748ddb708abb9d056171a12afee4412932e834994e1318af46e8ae96"

  url "https://github.com/GiroCrab/GiroCrab/releases/download/v#{version}/GiroCrab-macOS-arm64.dmg"
  name "GiroCrab"
  desc "Local-first macOS banking and personal finance app (FinTS/HBCI)"
  homepage "https://github.com/GiroCrab/GiroCrab"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :sonoma"

  app "GiroCrab.app"

  zap trash: [
    "~/Library/Application Support/GiroCrab",
    "~/Library/Caches/de.girocrab.app",
    "~/Library/Preferences/de.girocrab.app.plist",
    "~/Library/Saved Application State/de.girocrab.app.savedState",
  ]
end
