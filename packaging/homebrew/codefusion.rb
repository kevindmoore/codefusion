# Homebrew cask template. tool/release_mac.sh fills in the version and
# sha256 and writes the result to build/release/codefusion.rb. Copy that
# file to Casks/codefusion.rb in a tap repo (github.com/<you>/homebrew-codefusion)
# so people can run:
#
#   brew install --cask kevindmoore/codefusion/codefusion
cask "codefusion" do
  version "__VERSION__"
  sha256 "__SHA256__"

  url "https://github.com/kevindmoore/codefusion/releases/download/v#{version}/CodeFusion-#{version}.dmg"
  name "CodeFusion"
  desc "Desktop and phone workspace for AI coding agents"
  homepage "https://github.com/kevindmoore/codefusion"

  # The bundled Host is built for Apple silicon only.
  depends_on arch: :arm64
  depends_on macos: ">= :monterey"

  app "CodeFusion.app"

  zap trash: [
    "~/.codefusion",
    "~/Library/Application Support/com.mastertechsoftware.codefusion",
    "~/Library/Preferences/com.mastertechsoftware.codefusion.plist",
  ]
end
