import AppKit
import CoreImage
import SwiftUI

/// Now Playing for Apple Music and Spotify.
///
/// Track changes arrive as distributed notifications, which need no permission. Artwork,
/// the playback position and the play/pause/skip controls go through AppleScript, which
/// asks the user once for Automation access. AppleScript only runs while the player is
/// already open, so it never launches Music or Spotify by itself.
@MainActor
final class MediaController: ObservableObject {
    enum Player: String {
        case music = "Music"
        case spotify = "Spotify"

        var bundleID: String {
            switch self {
            case .music: return "com.apple.Music"
            case .spotify: return "com.spotify.client"
            }
        }
    }

    @Published private(set) var player: Player?
    @Published private(set) var title = ""
    @Published private(set) var artist = ""
    @Published private(set) var album = ""
    @Published private(set) var isPlaying = false
    @Published private(set) var artwork: NSImage?
    @Published private(set) var accent: Color = .white
    @Published private(set) var duration: Double = 0
    /// Position at `positionDate`; the live position is extrapolated while playing.
    @Published private(set) var position: Double = 0
    @Published private(set) var positionDate = Date()
    /// Whether the compact media activity is shown. Stays on for a moment after pausing.
    @Published private(set) var isVisible = false

    private let scriptQueue = DispatchQueue(label: "island.applescript", qos: .userInitiated)
    private var hideTask: Task<Void, Never>?
    private var artworkKey = ""

    /// System-wide Now Playing; when it works, it replaces the Music/Spotify-only path.
    private let adapter = NowPlayingAdapter()
    private var usesAdapter = false
    private var sourceBundleID: String?
    private var lastArtworkData = ""

    init() {
        startAdapter()
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: .init("com.spotify.client.PlaybackStateChanged"), object: nil, queue: .main) { [weak self] note in
            let info = note.userInfo ?? [:]
            MainActor.assumeIsolated { self?.handle(info: info, from: .spotify) }
        }
        center.addObserver(forName: .init("com.apple.Music.playerInfo"), object: nil, queue: .main) { [weak self] note in
            let info = note.userInfo ?? [:]
            MainActor.assumeIsolated { self?.handle(info: info, from: .music) }
        }
        // Pick up whatever is already playing at launch.
        for candidate in [Player.spotify, .music] where Self.isRunning(candidate) {
            refresh(candidate)
        }
    }

    var hasTrack: Bool { !title.isEmpty }

    func livePosition(at date: Date = Date()) -> Double {
        guard isPlaying else { return position }
        return min(duration, position + date.timeIntervalSince(positionDate))
    }

    // MARK: - Controls

    func togglePlayPause() {
        // Optimistic update so the button reacts instantly.
        if usesAdapter {
            setPlaying(!isPlaying, position: livePosition())
            adapter?.send(.togglePlayPause)
            return
        }
        guard let player else { return }
        setPlaying(!isPlaying, position: livePosition())
        run("tell application \"\(player.rawValue)\" to playpause", for: player)
    }

    func next() {
        if usesAdapter { adapter?.send(.nextTrack); return }
        guard let player else { return }
        run("tell application \"\(player.rawValue)\" to next track", for: player)
    }

    func previous() {
        if usesAdapter { adapter?.send(.previousTrack); return }
        guard let player else { return }
        run("tell application \"\(player.rawValue)\" to previous track", for: player)
    }

    func seek(to seconds: Double) {
        if usesAdapter {
            position = seconds
            positionDate = Date()
            adapter?.seek(to: seconds)
            return
        }
        guard let player else { return }
        position = seconds
        positionDate = Date()
        run("tell application \"\(player.rawValue)\" to set player position to \(seconds)", for: player)
    }

    func openPlayer() {
        guard let bundleID = sourceBundleID ?? player?.bundleID,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }

    // MARK: - Notifications

    private func handle(info: [AnyHashable: Any], from source: Player) {
        guard !usesAdapter else { return }
        let state = info["Player State"] as? String ?? ""
        if state == "Stopped" {
            if player == source { clear() }
            return
        }
        // While one player is playing, ignore pauses coming from the other one.
        if let player, player != source, isPlaying, state != "Playing" { return }

        player = source
        let newTitle = info["Name"] as? String ?? title
        let changedTrack = newTitle != title
        title = newTitle
        artist = info["Artist"] as? String ?? artist
        album = info["Album"] as? String ?? album

        if let ms = (info["Duration"] as? NSNumber) ?? (info["Total Time"] as? NSNumber) {
            duration = ms.doubleValue / 1000
        }
        let pos = (info["Playback Position"] as? NSNumber)?.doubleValue
        setPlaying(state == "Playing", position: pos ?? (changedTrack ? 0 : livePosition()))

        if changedTrack || artwork == nil { loadArtwork(for: source) }
        if pos == nil { refreshPosition(source) }
    }

    private func setPlaying(_ playing: Bool, position newPosition: Double, at date: Date = Date()) {
        position = newPosition
        positionDate = date
        if isPlaying != playing {
            withAnimation(.islandContent) { isPlaying = playing }
        }
        hideTask?.cancel()
        if playing {
            if !isVisible { withAnimation(.islandOpen) { isVisible = true } }
        } else {
            hideTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled else { return }
                withAnimation(.islandClose) { self?.isVisible = false }
            }
        }
    }

    private func clear() {
        hideTask?.cancel()
        withAnimation(.islandClose) {
            isVisible = false
            isPlaying = false
        }
        title = ""
        artist = ""
        album = ""
        artwork = nil
        artworkKey = ""
        accent = .white
        player = nil
        sourceBundleID = nil
        lastArtworkData = ""
    }

    // MARK: - System-wide Now Playing

    /// Starts the system-wide stream. Music/Spotify notifications keep working until the
    /// adapter delivers its first track, so nothing is lost if the adapter is blocked.
    private func startAdapter() {
        guard let adapter else { return }
        adapter.onUpdate = { [weak self] state in self?.apply(adapterState: state) }
        adapter.start()
    }

    private func apply(adapterState state: [String: Any]) {
        let newTitle = state["title"] as? String ?? ""
        if !newTitle.isEmpty { usesAdapter = true }
        guard usesAdapter else { return }
        guard !newTitle.isEmpty else {
            if hasTrack { clear() }
            return
        }
        sourceBundleID = state["parentApplicationBundleIdentifier"] as? String
            ?? state["bundleIdentifier"] as? String
        player = sourceBundleID.flatMap { id in [Player.music, .spotify].first { $0.bundleID == id } }
        let changedTrack = newTitle != title
        title = newTitle
        artist = state["artist"] as? String ?? ""
        album = state["album"] as? String ?? ""
        duration = ((state["durationMicros"] as? NSNumber)?.doubleValue ?? 0) / 1_000_000

        let elapsed = ((state["elapsedTimeMicros"] as? NSNumber)?.doubleValue ?? 0) / 1_000_000
        let stamp = (state["timestampEpochMicros"] as? NSNumber).map {
            Date(timeIntervalSince1970: $0.doubleValue / 1_000_000)
        } ?? Date()
        setPlaying(state["playing"] as? Bool ?? false, position: elapsed, at: stamp)

        let artworkData = state["artworkData"] as? String ?? ""
        if artworkData != lastArtworkData || changedTrack {
            lastArtworkData = artworkData
            let key = "adapter|\(title)|\(album)|\(artworkData.count)"
            artworkKey = key
            let image = Data(base64Encoded: artworkData).flatMap(NSImage.init(data:))
            apply(artwork: image, key: key)
        }
    }

    // MARK: - AppleScript

    private static func isRunning(_ player: Player) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: player.bundleID).isEmpty
    }

    /// Runs a script off the main thread, only if the player is open.
    private func run(_ source: String, for player: Player, completion: (@MainActor (NSAppleEventDescriptor?) -> Void)? = nil) {
        guard Self.isRunning(player) else { return }
        scriptQueue.async {
            var error: NSDictionary?
            let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
            if let error { NSLog("CrowSight Island AppleScript: \(error)") }
            let descriptor = result
            DispatchQueue.main.async {
                MainActor.assumeIsolated { completion?(descriptor) }
            }
        }
    }

    private func refresh(_ source: Player) {
        let script = """
        tell application "\(source.rawValue)"
            if player state is stopped then return {"Stopped", "", "", "", 0, 0}
            set t to current track
            return {player state as string, name of t, artist of t, album of t, duration of t, player position}
        end tell
        """
        run(script, for: source) { [weak self] desc in
            guard let self, let desc, desc.numberOfItems >= 6 else { return }
            let state = desc.atIndex(1)?.stringValue ?? ""
            var duration = desc.atIndex(5)?.doubleValue ?? 0
            // Spotify reports milliseconds, Music reports seconds.
            if source == .spotify { duration /= 1000 }
            let info: [String: Any] = [
                "Player State": state.capitalized,
                "Name": desc.atIndex(2)?.stringValue ?? "",
                "Artist": desc.atIndex(3)?.stringValue ?? "",
                "Album": desc.atIndex(4)?.stringValue ?? "",
                "Duration": NSNumber(value: duration * 1000),
                "Playback Position": NSNumber(value: desc.atIndex(6)?.doubleValue ?? 0),
            ]
            guard !(info["Name"] as? String ?? "").isEmpty else { return }
            self.handle(info: info, from: source)
        }
    }

    private func refreshPosition(_ source: Player) {
        run("tell application \"\(source.rawValue)\" to return player position", for: source) { [weak self] desc in
            guard let self, let value = desc?.doubleValue, self.player == source else { return }
            self.position = value
            self.positionDate = Date()
        }
    }

    private func loadArtwork(for source: Player) {
        let key = "\(source.rawValue)|\(title)|\(album)"
        guard key != artworkKey else { return }
        artworkKey = key
        switch source {
        case .spotify:
            run("tell application \"Spotify\" to return artwork url of current track", for: source) { [weak self] desc in
                guard let string = desc?.stringValue, let url = URL(string: string) else { return }
                Task { [weak self] in
                    guard let (data, _) = try? await URLSession.shared.data(from: url),
                          let image = NSImage(data: data) else { return }
                    self?.apply(artwork: image, key: key)
                }
            }
        case .music:
            run("tell application \"Music\" to return raw data of artwork 1 of current track", for: source) { [weak self] desc in
                guard let data = desc?.data, let image = NSImage(data: data) else {
                    self?.apply(artwork: nil, key: key)
                    return
                }
                self?.apply(artwork: image, key: key)
            }
        }
    }

    private func apply(artwork image: NSImage?, key: String) {
        guard key == artworkKey else { return }
        withAnimation(.islandContent) {
            artwork = image
            accent = image.flatMap(Self.accentColor(of:)) ?? .white
        }
    }

    /// Average color of the artwork, lifted so it stays visible on black.
    private static func accentColor(of image: NSImage) -> Color? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let input = CIImage(cgImage: cg)
        guard let filter = CIFilter(name: "CIAreaAverage", parameters: [
            kCIInputImageKey: input,
            kCIInputExtentKey: CIVector(cgRect: input.extent),
        ]), let output = filter.outputImage else { return nil }

        var pixel = [UInt8](repeating: 0, count: 4)
        CIContext(options: [.workingColorSpace: NSNull()]).render(
            output, toBitmap: &pixel, rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8, colorSpace: nil
        )
        let base = NSColor(
            srgbRed: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255,
            blue: CGFloat(pixel[2]) / 255, alpha: 1
        )
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        base.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return Color(hue: h, saturation: min(1, s * 1.25), brightness: max(0.72, b))
    }
}
