import AppKit
import CryptoKit

/// Downloads a release zip from GitHub, checks it, swaps the app and relaunches.
///
/// Lively is not notarized, so the checks prove the download is the file GitHub
/// lists for the release (SHA-256) and is an intact, newer Lively. They cannot
/// prove who built it: whoever controls the repository's releases controls updates.
@MainActor
public final class UpdateInstaller: ObservableObject {
    public static let shared = UpdateInstaller()

    @Published public private(set) var isInstalling = false
    @Published public private(set) var errorMessage: String?

    struct InstallError: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    public func installAndRelaunch(checker: UpdateChecker = .shared) async {
        guard !isInstalling else { return }
        guard let asset = checker.asset, let version = checker.availableVersion else {
            checker.openReleasePage()
            return
        }
        isInstalling = true
        errorMessage = nil
        defer { isInstalling = false }
        do {
            let target = Bundle.main.bundleURL
            guard target.pathExtension == "app",
                  FileManager.default.isWritableFile(atPath: target.deletingLastPathComponent().path) else {
                throw InstallError("Lively can't replace itself here. Download it from the release page.")
            }
            let (downloaded, _) = try await URLSession.shared.download(from: asset.url)
            try await Self.install(zip: downloaded, sha256: asset.sha256, version: version, over: target)
            try Self.relaunch(target)
            NSApp.terminate(nil)
        } catch {
            errorMessage = error.localizedDescription
            LivelyLogger.updater.error("Update failed: \(error.localizedDescription)")
        }
    }

    nonisolated static func matches(_ data: Data, sha256: String) -> Bool {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == sha256.lowercased()
    }

    nonisolated static func install(zip: URL, sha256: String, version: String, over target: URL,
                                    identifier: String? = Bundle.main.bundleIdentifier) async throws {
        let files = FileManager.default
        guard matches(try Data(contentsOf: zip), sha256: sha256) else {
            throw InstallError("The download didn't match the release. Nothing was changed.")
        }
        let work = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: target, create: true)
        defer { try? files.removeItem(at: work) }
        try run("/usr/bin/ditto", ["-x", "-k", zip.path, work.path])

        let app = work.appendingPathComponent("Lively.app")
        let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
        guard info?["CFBundleIdentifier"] as? String == identifier,
              info?["CFBundleShortVersionString"] as? String == version else {
            throw InstallError("The download isn't the expected version of Lively.")
        }
        try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", app.path])
        _ = try files.replaceItemAt(target, withItemAt: app)
    }

    nonisolated private static func run(_ tool: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw InstallError("The downloaded app failed its integrity check.")
        }
    }

    /// Waits for this process to exit, then opens the new copy.
    private static func relaunch(_ app: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; open \"$2\"",
                             "sh", String(ProcessInfo.processInfo.processIdentifier), app.path]
        try process.run()
    }
}
