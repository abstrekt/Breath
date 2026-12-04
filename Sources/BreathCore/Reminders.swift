import Foundation

/// A time-of-day range with no reminders. Times are minutes after midnight (0...1439).
/// The range may cross midnight (22:00 → 07:00). Start is included, end is not.
/// Start == end means an empty range.
public struct QuietHours: Equatable, Sendable {
    public var enabled: Bool
    public var startMinute: Int
    public var endMinute: Int

    public init(enabled: Bool, startMinute: Int, endMinute: Int) {
        self.enabled = enabled
        self.startMinute = startMinute
        self.endMinute = endMinute
    }

    public func contains(minuteOfDay m: Int) -> Bool {
        guard enabled, startMinute != endMinute else { return false }
        if startMinute < endMinute {
            return m >= startMinute && m < endMinute
        }
        return m >= startMinute || m < endMinute
    }

    public func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return contains(minuteOfDay: (c.hour ?? 0) * 60 + (c.minute ?? 0))
    }
}

public enum IntervalUnit: String, CaseIterable, Sendable {
    // Raw values are what gets stored in UserDefaults ("intervalUnit"); keep them stable.
    case minutes = "Minutes"
    case hours = "Hours"

    public var seconds: TimeInterval { self == .minutes ? 60 : 3600 }
}

/// Decides what a reminder does when its timer fires.
public enum ReminderDecision: Equatable, Sendable {
    case notify
    case skipQuietHours
    case skipPaused
    case skipSessionRunning
}

public enum ReminderPolicy {
    public static func interval(value: Int, unit: IntervalUnit) -> TimeInterval {
        Double(max(1, value)) * unit.seconds
    }

    public static func decide(at date: Date, paused: Bool, sessionRunning: Bool,
                              quietHours: QuietHours, calendar: Calendar = .current) -> ReminderDecision {
        if paused { return .skipPaused }
        if sessionRunning { return .skipSessionRunning }
        if quietHours.contains(date, calendar: calendar) { return .skipQuietHours }
        return .notify
    }
}
