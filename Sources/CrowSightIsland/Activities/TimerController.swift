import Foundation
import SwiftUI

/// A countdown timer that shows as a live activity, like the iPhone Clock timer.
@MainActor
final class TimerController: ObservableObject {
    @Published private(set) var duration: TimeInterval = 0
    /// When the running timer ends. Nil while paused or idle.
    @Published private(set) var endDate: Date?
    /// Time left while paused.
    @Published private(set) var pausedRemaining: TimeInterval?

    var onFinish: (() -> Void)?
    var onStart: (() -> Void)?

    private var finishTask: Task<Void, Never>?

    static let presets: [Int] = [1, 3, 5, 10, 15, 25]

    var isActive: Bool { endDate != nil || pausedRemaining != nil }
    var isPaused: Bool { pausedRemaining != nil }

    func remaining(at date: Date = Date()) -> TimeInterval {
        if let pausedRemaining { return pausedRemaining }
        guard let endDate else { return 0 }
        return max(0, endDate.timeIntervalSince(date))
    }

    /// Fraction of time left, from 1 down to 0.
    func progress(at date: Date = Date()) -> Double {
        guard duration > 0 else { return 0 }
        return remaining(at: date) / duration
    }

    func start(minutes: Int) {
        duration = TimeInterval(minutes * 60)
        withAnimation(.islandOpen) {
            pausedRemaining = nil
            endDate = Date().addingTimeInterval(duration)
        }
        schedule()
        onStart?()
    }

    func pause() {
        guard let endDate else { return }
        finishTask?.cancel()
        withAnimation(.islandContent) {
            pausedRemaining = max(0, endDate.timeIntervalSinceNow)
            self.endDate = nil
        }
    }

    func resume() {
        guard let pausedRemaining else { return }
        withAnimation(.islandContent) {
            endDate = Date().addingTimeInterval(pausedRemaining)
            self.pausedRemaining = nil
        }
        schedule()
    }

    func addMinute() {
        duration += 60
        if let pausedRemaining {
            self.pausedRemaining = pausedRemaining + 60
        } else if let endDate {
            self.endDate = endDate.addingTimeInterval(60)
            schedule()
        }
    }

    func cancel() {
        finishTask?.cancel()
        withAnimation(.islandClose) {
            endDate = nil
            pausedRemaining = nil
        }
    }

    private func schedule() {
        finishTask?.cancel()
        guard let endDate else { return }
        finishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, endDate.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self else { return }
            withAnimation(.islandClose) {
                self.endDate = nil
                self.pausedRemaining = nil
            }
            self.onFinish?()
        }
    }

    /// Formats seconds as m:ss, or h:mm:ss for an hour or more.
    static func clockString(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        let ss = s < 10 ? "0\(s)" : "\(s)"
        if h > 0 {
            let mm = m < 10 ? "0\(m)" : "\(m)"
            return "\(h):\(mm):\(ss)"
        }
        return "\(m):\(ss)"
    }
}

/// Orange countdown ring.
struct TimerRing: View {
    let progress: Double
    var lineWidth: CGFloat = 5

    var body: some View {
        ZStack {
            Circle().stroke(IslandColor.orange.opacity(0.25), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(IslandColor.orange, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: progress)
        }
    }
}
