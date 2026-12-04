import Foundation

/// How long a session runs before it stops on its own.
public enum SessionLength: Equatable, Sendable {
    case breaths(Int)
    case minutes(Int)

    /// Number of whole breaths the session runs. A minutes-based session finishes the breath that
    /// is in progress when time runs out, so it never stops mid-exhale.
    public func breathCount(for technique: Technique) -> Int {
        switch self {
        case .breaths(let n):
            return max(1, n)
        case .minutes(let m):
            let seconds = Double(max(1, m)) * 60
            return max(1, Int((seconds / technique.cycleDuration).rounded(.up)))
        }
    }
}

/// A snapshot of where a session is at a given moment.
public struct BreathState: Equatable, Sendable {
    public let phase: PhaseKind
    /// 0...1 progress through the current phase.
    public let phaseProgress: Double
    /// Circle size, 0 (smallest) ... 1 (biggest), eased.
    public let scale: Double
    /// 1-based number of the breath in progress.
    public let breathNumber: Int
    /// Seconds left in the current phase, rounded up (for the countdown label).
    public let secondsLeftInPhase: Int
    public let isFinished: Bool
}

/// Pure function of elapsed time → breath state. The app asks it ~30 times a second.
public struct BreathClock: Sendable {
    public let technique: Technique
    /// nil = continuous mode: never finishes.
    public let totalBreaths: Int?

    public init(technique: Technique, length: SessionLength?) {
        self.technique = technique
        self.totalBreaths = length?.breathCount(for: technique)
    }

    /// Total session seconds, or nil when continuous.
    public var totalDuration: TimeInterval? {
        totalBreaths.map { Double($0) * technique.cycleDuration }
    }

    public func state(at elapsed: TimeInterval) -> BreathState {
        let phases = technique.phases
        let cycle = technique.cycleDuration
        let t = max(0, elapsed)

        if let total = totalDuration, t >= total {
            return BreathState(phase: .exhale, phaseProgress: 1, scale: 0,
                               breathNumber: totalBreaths ?? 1, secondsLeftInPhase: 0,
                               isFinished: true)
        }

        let breathIndex = Int(t / cycle)
        var inCycle = t - Double(breathIndex) * cycle
        // A session starts small: the scale before the first phase is the last phase's end scale.
        var startScale = phases.last?.endScale ?? 0
        for phase in phases {
            if inCycle < phase.duration {
                let p = phase.duration > 0 ? inCycle / phase.duration : 1
                let eased = (1 - cos(p * .pi)) / 2
                let scale = startScale + (phase.endScale - startScale) * eased
                let left = Int((phase.duration - inCycle).rounded(.up))
                return BreathState(phase: phase.kind, phaseProgress: p, scale: scale,
                                   breathNumber: breathIndex + 1,
                                   secondsLeftInPhase: max(1, left), isFinished: false)
            }
            inCycle -= phase.duration
            startScale = phase.endScale
        }
        // Floating-point edge at the very end of a cycle.
        let last = phases[phases.count - 1]
        return BreathState(phase: last.kind, phaseProgress: 1, scale: last.endScale,
                           breathNumber: breathIndex + 1, secondsLeftInPhase: 1, isFinished: false)
    }
}
