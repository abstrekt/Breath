import AppKit
import BreathCore
import SwiftUI
import UserNotifications

/// A thin line under the title. While a session runs it fills with the inhale, stays full on a
/// hold and empties with the exhale. With no session it looks like a plain divider.
struct BreathBar: View {
    @ObservedObject var session: Session

    var body: some View {
        let _ = DebugCommands.barRenders += 1
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.2))
                if let s = session.state {
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: max(3, geo.size.width * CGFloat(s.scale)))
                }
            }
        }
        .frame(height: 3)
        .accessibilityLabel(session.state.map { "Breathing: \($0.phase.label)" } ?? "No session")
    }
}

/// Things the popover can ask the app to do.
struct AppActions {
    var start: () -> Void
    var stop: () -> Void
    var quit: () -> Void
    var allowNotifications: () -> Void
}

final class UIState: ObservableObject {
    @Published var loginError: String?
}

struct PopoverContentView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var session: SessionSummary
    @ObservedObject var scheduler: ReminderScheduler
    @ObservedObject var notifier: Notifier
    @ObservedObject var ui: UIState
    /// Not observed here: only `BreathBar` watches it, so the 30-per-second updates redraw the bar
    /// and nothing else in the popover.
    let breath: Session
    var actions: AppActions

    var body: some View {
        let _ = DebugCommands.popoverRenders += 1  // debug snapshots report this count
        VStack(alignment: .leading, spacing: 12) {
            header
            BreathBar(session: breath)
            breathingSection
            Divider()
            reminderSection
            Divider()
            appSection
        }
        .padding(16)
        .frame(width: 340)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Header: start/stop and live state

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Breath").font(.headline)
                Text(statusLine).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if session.isRunning {
                Button("Stop", action: actions.stop).keyboardShortcut(.cancelAction)
            } else {
                Button("Start now", action: actions.start).keyboardShortcut(.defaultAction)
            }
        }
    }

    private var statusLine: String {
        if let line = session.line { return line }
        return reminderLine
    }

    private var reminderLine: String {
        if settings.pauseTimer { return "Reminders paused" }
        guard let next = scheduler.nextFire else { return "No reminder scheduled" }
        let t = next.formatted(date: .omitted, time: .shortened)
        if settings.quietHours.contains(next) { return "Next reminder \(t) (quiet hours, skipped)" }
        return "Next reminder at \(t)"
    }

    // MARK: Breathing

    private var breathingSection: some View {
        // Labels sit in their own column so they never truncate or wrap.
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                Text("Technique").gridColumnAlignment(.trailing)
                Picker("Technique", selection: $settings.technique) {
                    ForEach(Technique.allCases) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            GridRow {
                Text("Length")
                HStack(spacing: 8) {
                    Picker("Length", selection: $settings.lengthKind) {
                        ForEach(LengthKind.allCases) { Text($0.label).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .fixedSize()
                    if settings.lengthKind == .breaths {
                        Stepper("\(settings.lengthBreaths)", value: $settings.lengthBreaths, in: 1...100)
                            .fixedSize()
                    } else {
                        Stepper("\(settings.lengthMinutes) min", value: $settings.lengthMinutes, in: 1...60)
                            .fixedSize()
                    }
                }
                .disabled(settings.continuousMode)
            }
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Toggle("Run until stopped", isOn: $settings.continuousMode)
            }
            GridRow {
                Text("Show on")
                Picker("Show on", selection: $settings.displayMode) {
                    ForEach(DisplayMode.allCases) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                // Natural size only. Without this, each popover redraw could leave the control at its
                // natural width (214 pt) or stretched to the column (244 pt), so it flickered.
                .fixedSize()
            }
        }
    }

    // MARK: Reminders

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Remind me every")
                Stepper("\(settings.intervalValue)", value: $settings.intervalValue, in: 1...240)
                    .fixedSize()
                    .layoutPriority(1)
                Picker("", selection: $settings.intervalUnit) {
                    Text("min").tag(IntervalUnit.minutes)
                    Text("hours").tag(IntervalUnit.hours)
                }
                .labelsHidden()
                .fixedSize()
            }
            Toggle("Pause reminders", isOn: $settings.pauseTimer)
            Toggle("Quiet hours", isOn: $settings.quietEnabled)
            if settings.quietEnabled {
                HStack {
                    DatePicker("From", selection: minuteBinding(\.quietStart), displayedComponents: .hourAndMinute)
                    DatePicker("to", selection: minuteBinding(\.quietEnd), displayedComponents: .hourAndMinute)
                }
                .datePickerStyle(.field)
            }
            notificationWarning
        }
    }

    @ViewBuilder private var notificationWarning: some View {
        switch notifier.authorization {
        case .denied:
            HStack {
                Text("Notifications are off for Breath.").font(.caption).foregroundStyle(.orange)
                Button("Open Settings", action: actions.allowNotifications).controlSize(.small)
            }
        case .notDetermined:
            HStack {
                Text("Breath needs permission to remind you.").font(.caption).foregroundStyle(.orange)
                Button("Allow", action: actions.allowNotifications).controlSize(.small)
            }
        default:
            if let err = notifier.lastError {
                Text(err).font(.caption).foregroundStyle(.orange)
            }
        }
    }

    // MARK: App

    private var appSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Show in Dock", isOn: $settings.showInDock)
            Toggle("Start at login", isOn: $settings.startAtLogin)
            if let err = ui.loginError {
                Text(err).font(.caption).foregroundStyle(.orange)
            }
            HStack {
                Spacer()
                Button(action: actions.quit) { Label("Quit Breath", systemImage: "power") }
                    .controlSize(.small)
            }
        }
    }

    /// Binds a minutes-after-midnight setting to a DatePicker.
    private func minuteBinding(_ key: ReferenceWritableKeyPath<Settings, Int>) -> Binding<Date> {
        Binding(
            get: {
                let m = settings[keyPath: key]
                return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                settings[keyPath: key] = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        )
    }
}
