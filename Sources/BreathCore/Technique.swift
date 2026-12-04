import Foundation

/// What the body does during one phase of a breath.
public enum PhaseKind: String, Sendable {
    case inhale
    case topUp      // the short second inhale of the physiological sigh
    case holdFull   // hold with full lungs
    case exhale
    case holdEmpty  // hold with empty lungs

    public var label: String {
        switch self {
        case .inhale: return "Inhale"
        case .topUp: return "Inhale again"
        case .holdFull, .holdEmpty: return "Hold"
        case .exhale: return "Exhale"
        }
    }
}

/// One phase: how long it lasts and the circle size (0 = smallest, 1 = biggest) it ends at.
public struct Phase: Equatable, Sendable {
    public let kind: PhaseKind
    public let duration: TimeInterval
    public let endScale: Double

    public init(_ kind: PhaseKind, _ duration: TimeInterval, endScale: Double) {
        self.kind = kind
        self.duration = duration
        self.endScale = endScale
    }
}

/// A breathing technique: the phases of one breath, repeated.
public enum Technique: String, CaseIterable, Identifiable, Sendable {
    case box
    case relax478
    case coherent
    case physiologicalSigh

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .box: return "Box 4-4-4-4"
        case .relax478: return "4-7-8"
        case .coherent: return "Coherent 5.5"
        case .physiologicalSigh: return "Physiological sigh"
        }
    }

    public var phases: [Phase] {
        switch self {
        case .box:
            return [Phase(.inhale, 4, endScale: 1), Phase(.holdFull, 4, endScale: 1),
                    Phase(.exhale, 4, endScale: 0), Phase(.holdEmpty, 4, endScale: 0)]
        case .relax478:
            return [Phase(.inhale, 4, endScale: 1), Phase(.holdFull, 7, endScale: 1),
                    Phase(.exhale, 8, endScale: 0)]
        case .coherent:
            return [Phase(.inhale, 5.5, endScale: 1), Phase(.exhale, 5.5, endScale: 0)]
        case .physiologicalSigh:
            // Long inhale to most of the way, short top-up inhale to full, long exhale.
            return [Phase(.inhale, 3, endScale: 0.8), Phase(.topUp, 1, endScale: 1),
                    Phase(.exhale, 7, endScale: 0)]
        }
    }

    /// Seconds for one full breath.
    public var cycleDuration: TimeInterval { phases.reduce(0) { $0 + $1.duration } }
}
