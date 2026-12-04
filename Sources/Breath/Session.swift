import Foundation
import BreathCore

/// What the popover shows about the running session. It changes only when the phase or breath
/// number changes (every few seconds), not on every tick: a popover that re-renders 30 times a
/// second makes its segmented controls flicker.
final class SessionSummary: ObservableObject {
    @Published fileprivate(set) var isRunning = false
    /// "Inhale · breath 2 of 6", or nil when no session runs.
    @Published fileprivate(set) var line: String?
}

/// Runs one breathing session: ticks ~30 times a second and publishes the breath state.
/// The overlay circle and the menu bar icon both read `state`, so they stay in sync.
/// The popover reads `summary` instead.
final class Session: ObservableObject {
    let summary = SessionSummary()
    @Published private(set) var state: BreathState?
    @Published private(set) var isRunning = false
    private(set) var clock: BreathClock?
    private var startDate = Date()
    private var timer: Timer?

    /// Called on every tick while running, and once with nil when the session ends.
    var onTick: ((BreathState?) -> Void)?

    var totalBreaths: Int? { clock?.totalBreaths }

    func start(technique: Technique, length: SessionLength?) {
        stop()
        clock = BreathClock(technique: technique, length: length)
        startDate = Date()
        isRunning = true
        Log.write("session start technique=\(technique.rawValue) breaths=\(clock?.totalBreaths.map(String.init) ?? "continuous")")
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        tick()
    }

    func stop() {
        guard isRunning else { return }
        timer?.invalidate()
        timer = nil
        isRunning = false
        state = nil
        summary.isRunning = false
        summary.line = nil
        Log.write("session stop after \(String(format: "%.1f", Date().timeIntervalSince(startDate)))s")
        onTick?(nil)
    }

    private func tick() {
        guard let clock else { return }
        let s = clock.state(at: Date().timeIntervalSince(startDate))
        if s.isFinished {
            Log.write("session finished: \(clock.totalBreaths ?? 0) breaths done")
            stop()
            return
        }
        state = s
        let of = clock.totalBreaths.map { " of \($0)" } ?? ""
        let line = "\(s.phase.label) · breath \(s.breathNumber)\(of)"
        if summary.line != line { summary.line = line }
        if !summary.isRunning { summary.isRunning = true }
        onTick?(s)
    }
}
