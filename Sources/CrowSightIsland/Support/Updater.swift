import AppKit

/// Checks GitHub Releases for a newer version and installs it in place.
/// One small HTTPS request a day; nothing about the user or the Mac is sent.
@MainActor
final class Updater {
    static let shared = Updater()

    private let latestURL = URL(string: "https://api.github.com/repos/WhiteDragonul/CrowSight-Dynamic-Island-Mac/releases/latest")!
    private let releasesPage = URL(string: "https://github.com/WhiteDragonul/CrowSight-Dynamic-Island-Mac/releases/latest")!
    private var busy = false

    private var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Checks shortly after launch, then once a day, while automatic updates are on.
    func startAutomaticChecks() {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            while !Task.isCancelled {
                if Settings.shared.autoUpdate { await self?.check(userInitiated: false) }
                try? await Task.sleep(for: .seconds(24 * 60 * 60))
            }
        }
    }

    func check(userInitiated: Bool) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }

        guard let release = await fetchLatest() else {
            if userInitiated { inform("Couldn't check for updates", "Check your internet connection and try again.") }
            return
        }
        guard Self.isNewer(release.version, than: currentVersion) else {
            if userInitiated { inform("You're up to date", "CrowSight Island \(currentVersion) is the latest version.") }
            return
        }

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "CrowSight Island \(release.version) is available"
        alert.informativeText = "You have \(currentVersion). The update installs in a few seconds and the island restarts."
        alert.addButton(withTitle: "Install and Restart")
        alert.addButton(withTitle: "Later")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        do {
            try await install(from: release.dmg)
        } catch {
            NSLog("CrowSight Island update failed: \(error)")
            inform("The update couldn't be installed", "The download page will open so you can install it by hand.")
            NSWorkspace.shared.open(releasesPage)
        }
    }

    // MARK: - GitHub

    private struct Release {
        let version: String
        let dmg: URL
    }

    private func fetchLatest() async -> Release? {
        var request = URLRequest(url: latestURL, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("CrowSightIsland", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String,
              let assets = json["assets"] as? [[String: Any]],
              let link = assets.compactMap({ $0["browser_download_url"] as? String }).first(where: { $0.hasSuffix(".dmg") }),
              let dmg = URL(string: link) else { return nil }
        return Release(version: tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV")), dmg: dmg)
    }

    nonisolated static func isNewer(_ candidate: String, than current: String) -> Bool {
        let a = candidate.split(separator: ".").map { Int($0) ?? 0 }
        let b = current.split(separator: ".").map { Int($0) ?? 0 }
        // A development build has no numeric version: never offer it updates.
        guard !b.isEmpty, b.contains(where: { $0 > 0 }) else { return false }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    // MARK: - Install

    private enum UpdateError: Error { case download, mount, invalidApp }

    /// Downloads the DMG, checks the app inside is CrowSight Island, swaps it in place and relaunches.
    private func install(from dmg: URL) async throws {
        let (downloaded, response) = try await URLSession.shared.download(from: dmg)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.download }

        let target = Bundle.main.bundleURL
        try await Task.detached {
            let fm = FileManager.default
            let work = fm.temporaryDirectory.appendingPathComponent("CrowSightUpdate-\(UUID().uuidString)")
            let mount = work.appendingPathComponent("mnt")
            try fm.createDirectory(at: mount, withIntermediateDirectories: true)
            defer { try? fm.removeItem(at: work) }

            guard Self.run("/usr/bin/hdiutil", ["attach", downloaded.path, "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path]) else {
                throw UpdateError.mount
            }
            defer { _ = Self.run("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }

            guard let app = try fm.contentsOfDirectory(at: mount, includingPropertiesForKeys: nil).first(where: { $0.pathExtension == "app" }),
                  Bundle(url: app)?.bundleIdentifier == Bundle.main.bundleIdentifier else {
                throw UpdateError.invalidApp
            }
            let staged = work.appendingPathComponent(app.lastPathComponent)
            guard Self.run("/usr/bin/ditto", [app.path, staged.path]) else { throw UpdateError.invalidApp }
            _ = try fm.replaceItemAt(target, withItemAt: staged)
        }.value

        // Relaunch the new copy once this one has quit.
        let relaunch = Process()
        relaunch.executableURL = URL(fileURLWithPath: "/bin/sh")
        relaunch.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", target.path]
        try relaunch.run()
        NSApp.terminate(nil)
    }

    nonisolated private static func run(_ tool: String, _ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }

    private func inform(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.runModal()
    }
}
