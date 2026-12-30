cask "lively" do
  version "1.3.0"
  sha256 "16cdd94d1b9b2fe2be8368530d804e1d3204775ed841f10eede05de8c51f08d5"

  url "https://github.com/harshabala/Lively/releases/download/v1.3.0/Lively-1.3.0-macOS.zip"
  name "Lively"
  desc "Native video wallpapers for every macOS Space and display"
  homepage "https://github.com/harshabala/Lively"

  depends_on macos: :sonoma

  app "Lively.app"

  # Lively is ad-hoc signed (no Apple Developer ID). Clear download quarantine
  # so Gatekeeper allows first launch without notarization.
  postflight do
    system_command "/usr/bin/xattr",
                   args: ["-dr", "com.apple.quarantine", "#{staged_path}/Lively.app"],
                   print_stderr: false
  end

  zap trash: [
    "~/Library/Application Support/Lively",
  ]
end
