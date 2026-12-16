import AppKit

/// Reads system-wide Now Playing (any app: browsers, Spotify, Music, podcasts...) through the
/// bundled mediaremote-adapter. Since macOS 15.4, apps can't use MediaRemote directly, but the
/// system Perl is allowed to, so the adapter runs as `/usr/bin/perl` and streams JSON lines.
/// See ThirdParty/mediaremote-adapter.
@MainActor
final class NowPlayingAdapter {
    /// Full current state (the adapter sends diffs; they are merged here).
    var onUpdate: (([String: Any]) -> Void)?

    private let script: URL
    private let framework: URL
    private var process: Process?
    private var buffer = Data()
    private var state: [String: Any] = [:]
    private var stopped = false
    private var failures = 0
    private var launchedAt = Date()

    /// Media command IDs from MediaRemote (MRCommand).
    enum Command: Int {
        case togglePlayPause = 2
        case nextTrack = 4
        case previousTrack = 5
    }

    /// Returns nil when the app runs outside its bundle (for example with `swift run`).
    init?() {
        guard let resources = Bundle.main.resourceURL else { return nil }
        let script = resources.appendingPathComponent("mediaremote-adapter.pl")
        let framework = resources.appendingPathComponent("MediaRemoteAdapter.framework")
        guard FileManager.default.fileExists(atPath: script.path),
              FileManager.default.fileExists(atPath: framework.path) else { return nil }
        self.script = script
        self.framework = framework
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        killLeftovers()
    }

    /// Stops adapter processes left behind by an earlier run that was killed (their parent is gone).
    private func killLeftovers() {
        let ps = Process()
        ps.executableURL = URL(fileURLWithPath: "/bin/ps")
        ps.arguments = ["-axo", "pid=,ppid=,command="]
        let pipe = Pipe()
        ps.standardOutput = pipe
        guard (try? ps.run()) != nil else { return }
        let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        ps.waitUntilExit()
        for line in output.split(separator: "\n") where line.contains("mediaremote-adapter.pl") && line.contains("CrowSight Island.app") {
            let fields = line.split(separator: " ", maxSplits: 2)
            guard fields.count == 3, fields[1] == "1", let pid = Int32(fields[0]) else { continue }
            kill(pid, SIGTERM)
        }
    }

    /// Kills the stream if this app is terminated by a signal, so it never outlives the app.
    private static var signalSources: [DispatchSourceSignal] = []
    static func installSignalHandlers(_ stop: @escaping () -> Void) {
        for sig in [SIGTERM, SIGINT, SIGHUP] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler {
                stop()
                exit(0)
            }
            source.resume()
            signalSources.append(source)
        }
    }

    func start() {
        stopped = false
        Self.installSignalHandlers { [weak self] in
            MainActor.assumeIsolated { self?.stop() }
        }
        launch()
    }

    func stop() {
        stopped = true
        process?.terminate()
        process = nil
    }

    func send(_ command: Command) {
        run(["send", String(command.rawValue)])
    }

    func seek(to seconds: Double) {
        run(["seek", String(Int(seconds * 1_000_000))])
    }

    // MARK: - Stream

    private func launch() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = [script.path, framework.path, "stream", "--micros", "--debounce=80"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice

        out.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.receive(data) }
            }
        }
        p.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.restartLater() }
            }
        }
        buffer.removeAll()
        state.removeAll()
        do {
            try p.run()
            process = p
            launchedAt = Date()
        } catch {
            NSLog("CrowSight Island: could not start Now Playing adapter: \(error.localizedDescription)")
        }
    }

    /// Restarts a stream that ended, backing off so a broken adapter never spins the CPU.
    /// Gives up after repeated quick failures (for example if a future macOS blocks it).
    private func restartLater() {
        process = nil
        guard !stopped else { return }
        failures = Date().timeIntervalSince(launchedAt) < 10 ? failures + 1 : 0
        guard failures < 5 else {
            NSLog("CrowSight Island: Now Playing adapter keeps failing; using Music/Spotify only")
            stopped = true
            return
        }
        let delay = min(60.0, 2.0 * pow(2.0, Double(failures)))
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard let self, !self.stopped, self.process == nil else { return }
            self.launch()
        }
    }

    private func receive(_ data: Data) {
        guard !data.isEmpty else { return }
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer[buffer.startIndex..<newline]
            buffer.removeSubrange(buffer.startIndex...newline)
            handle(line: Data(line))
        }
    }

    private func handle(line: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              object["type"] as? String == "data" else { return }
        let payload = object["payload"] as? [String: Any] ?? [:]
        if object["diff"] as? Bool == true {
            for (key, value) in payload {
                if value is NSNull { state.removeValue(forKey: key) } else { state[key] = value }
            }
        } else {
            state = payload
        }
        onUpdate?(state)
    }

    /// One-off command (send, seek) in its own short-lived process.
    private func run(_ arguments: [String]) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = [script.path, framework.path] + arguments
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
    }
}
