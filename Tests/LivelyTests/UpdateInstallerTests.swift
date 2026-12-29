import Foundation
import Testing
@testable import LivelyCore

struct UpdateInstallerTests {
    @Test func checksumMustMatch() {
        let data = Data("lively".utf8)
        #expect(!UpdateInstaller.matches(data, sha256: String(repeating: "0", count: 64)))
    }

    @Test func releaseAssetNeedsChecksumAndGitHubHost() {
        func release(_ url: String, _ digest: String) -> Data {
            Data("""
            {"tag_name":"v9.0.0","assets":[{"name":"Lively-9.0.0-macOS.zip","digest":"\(digest)","browser_download_url":"\(url)"}]}
            """.utf8)
        }
        let good = "https://github.com/harshabala/lively/releases/download/v9.0.0/Lively-9.0.0-macOS.zip"
        #expect(UpdateChecker.parseRelease(release(good, "sha256:ab"))?.asset?.sha256 == "ab")
        #expect(UpdateChecker.parseRelease(release(good, ""))?.asset == nil)
        #expect(UpdateChecker.parseRelease(release("https://example.com/a.zip", "sha256:ab"))?.asset == nil)
    }
}
