import Foundation
import BreathCore

/// Where the breath is shown. The raw values are what gets stored in UserDefaults ("displayMode").
enum DisplayMode: String, CaseIterable, Identifiable {
    case overlay = "Overlay"   // big circle on screen, static menu bar icon
    case menuBar = "Toolbar"   // circle hidden, the menu bar icon breathes
    case both = "Both"         // big circle and breathing menu bar icon

    var id: String { rawValue }
    var label: String {
        switch self {
        case .overlay: return "Circle"
        case .menuBar: return "Menu bar"
        case .both: return "Both"
        }
    }
    var showsCircle: Bool { self != .menuBar }
    var iconBreathes: Bool { self != .overlay }
}

enum LengthKind: String, CaseIterable, Identifiable {
    case breaths, minutes
    var id: String { rawValue }
    var label: String { self == .breaths ? "Breaths" : "Minutes" }
}

/// All user settings, saved in UserDefaults (domain io.github.abstrekt.breath).
final class Settings: ObservableObject {
    private let d = UserDefaults.standard

    // Stored settings
    @Published var intervalValue: Int { didSet { d.set(intervalValue, forKey: "intervalValue") } }
    @Published var intervalUnit: IntervalUnit { didSet { d.set(intervalUnit.rawValue, forKey: "intervalUnit") } }
    @Published var pauseTimer: Bool { didSet { d.set(pauseTimer, forKey: "pauseTimer") } }
    @Published var continuousMode: Bool { didSet { d.set(continuousMode, forKey: "continuousMode") } }
    @Published var showInDock: Bool { didSet { d.set(showInDock, forKey: "showInDock") } }
    @Published var startAtLogin: Bool { didSet { d.set(startAtLogin, forKey: "startAtLogin") } }
    @Published var displayMode: DisplayMode { didSet { d.set(displayMode.rawValue, forKey: "displayMode") } }

    // Session length and quiet hours
    @Published var technique: Technique { didSet { d.set(technique.rawValue, forKey: "technique") } }
    @Published var lengthKind: LengthKind { didSet { d.set(lengthKind.rawValue, forKey: "sessionLengthKind") } }
    @Published var lengthBreaths: Int { didSet { d.set(lengthBreaths, forKey: "sessionLengthBreaths") } }
    @Published var lengthMinutes: Int { didSet { d.set(lengthMinutes, forKey: "sessionLengthMinutes") } }
    @Published var quietEnabled: Bool { didSet { d.set(quietEnabled, forKey: "quietHoursEnabled") } }
    @Published var quietStart: Int { didSet { d.set(quietStart, forKey: "quietHoursStart") } }
    @Published var quietEnd: Int { didSet { d.set(quietEnd, forKey: "quietHoursEnd") } }

    init() {
        let d = UserDefaults.standard
        func int(_ k: String, _ def: Int) -> Int { d.object(forKey: k) == nil ? def : d.integer(forKey: k) }
        func bool(_ k: String, _ def: Bool) -> Bool { d.object(forKey: k) == nil ? def : d.bool(forKey: k) }
        intervalValue = int("intervalValue", 30)
        intervalUnit = IntervalUnit(rawValue: d.string(forKey: "intervalUnit") ?? "") ?? .minutes
        pauseTimer = bool("pauseTimer", false)
        continuousMode = bool("continuousMode", false)
        showInDock = bool("showInDock", false)
        startAtLogin = bool("startAtLogin", false)
        displayMode = DisplayMode(rawValue: d.string(forKey: "displayMode") ?? "") ?? .overlay
        technique = Technique(rawValue: d.string(forKey: "technique") ?? "") ?? .box
        lengthKind = LengthKind(rawValue: d.string(forKey: "sessionLengthKind") ?? "") ?? .breaths
        lengthBreaths = int("sessionLengthBreaths", 6)
        lengthMinutes = int("sessionLengthMinutes", 2)
        quietEnabled = bool("quietHoursEnabled", false)
        quietStart = int("quietHoursStart", 22 * 60)
        quietEnd = int("quietHoursEnd", 7 * 60)
    }

    /// nil in continuous mode (the session runs until stopped).
    var sessionLength: SessionLength? {
        if continuousMode { return nil }
        return lengthKind == .breaths ? .breaths(lengthBreaths) : .minutes(lengthMinutes)
    }

    var quietHours: QuietHours {
        QuietHours(enabled: quietEnabled, startMinute: quietStart, endMinute: quietEnd)
    }

    /// Reminder interval in seconds. `debugIntervalSeconds` (a hidden default) shortens it for testing.
    var reminderInterval: TimeInterval {
        let debug = d.double(forKey: "debugIntervalSeconds")
        if debug > 0 { return debug }
        return ReminderPolicy.interval(value: intervalValue, unit: intervalUnit)
    }
}
