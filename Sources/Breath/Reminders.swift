import Foundation
import BreathCore
import UserNotifications

/// Shows the "Time to breathe" notification with a Start button. No sound.
final class Notifier: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let category = "BREATH_REMINDER"
    static let startAction = "BREATH_START"

    @Published private(set) var authorization: UNAuthorizationStatus = .notDetermined
    @Published private(set) var lastError: String?
    /// Called when the user clicks Start (or the notification itself).
    var onStart: (() -> Void)?

    private var center: UNUserNotificationCenter { .current() }

    func setUp() {
        center.delegate = self
        let start = UNNotificationAction(identifier: Self.startAction, title: "Start", options: [.foreground])
        let cat = UNNotificationCategory(identifier: Self.category, actions: [start], intentIdentifiers: [], options: [])
        center.setNotificationCategories([cat])
        refreshStatus()
    }

    func requestPermission() {
        // .alert only: the reminder is silent by design.
        center.requestAuthorization(options: [.alert]) { granted, error in
            Log.write("notification permission granted=\(granted) error=\(error.map { "\($0)" } ?? "none")")
            DispatchQueue.main.async {
                self.lastError = error?.localizedDescription
                self.refreshStatus()
            }
        }
    }

    func refreshStatus() {
        center.getNotificationSettings { s in
            Log.write("notification status=\(s.authorizationStatus.rawValue) alert=\(s.alertSetting.rawValue)")
            DispatchQueue.main.async { self.authorization = s.authorizationStatus }
        }
    }

    func postReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Time to breathe"
        content.body = "Click Start for a short breathing session."
        content.categoryIdentifier = Self.category
        content.sound = nil
        let req = UNNotificationRequest(identifier: "breath.reminder", content: content, trigger: nil)
        center.add(req) { error in
            Log.write("reminder posted error=\(error.map { "\($0)" } ?? "none")")
            DispatchQueue.main.async { self.lastError = error?.localizedDescription }
        }
    }

    // Show the banner even when Breath is the active app.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let action = response.actionIdentifier
        Log.write("notification response action=\(action)")
        if action == Self.startAction || action == UNNotificationDefaultActionIdentifier {
            DispatchQueue.main.async { self.onStart?() }
        }
        completionHandler()
    }
}

/// Fires every N minutes/hours. Pausing keeps the time left; resuming continues from it.
final class ReminderScheduler: ObservableObject {
    @Published private(set) var nextFire: Date?
    /// Why the last reminder was not shown (nil when it was shown, or none fired yet).
    @Published private(set) var lastSkip: ReminderDecision?
    private var timer: Timer?
    private var interval: TimeInterval = 1800
    private var pausedRemaining: TimeInterval?

    /// Returns what to do when the timer fires; the app supplies settings and session state.
    var decide: ((Date) -> ReminderDecision)?
    var onNotify: (() -> Void)?

    /// Starts the countdown from the full interval (used at launch and when the interval changes).
    func restart(interval: TimeInterval, paused: Bool) {
        self.interval = interval
        timer?.invalidate(); timer = nil
        if paused {
            pausedRemaining = interval
            nextFire = nil
        } else {
            pausedRemaining = nil
            schedule(in: interval)
        }
        Log.write("reminders restart interval=\(Int(interval))s paused=\(paused)")
    }

    func setPaused(_ paused: Bool) {
        if paused {
            guard let next = nextFire else { return }
            pausedRemaining = max(1, next.timeIntervalSinceNow)
            timer?.invalidate(); timer = nil
            nextFire = nil
            Log.write("reminders paused, \(Int(pausedRemaining ?? 0))s left")
        } else {
            guard timer == nil else { return }
            let left = pausedRemaining ?? interval
            pausedRemaining = nil
            schedule(in: left)
            Log.write("reminders resumed, next in \(Int(left))s")
        }
    }

    /// Runs the reminder logic right now (debug only).
    func fireNow() { fire() }

    private func schedule(in seconds: TimeInterval) {
        timer?.invalidate()
        let fireDate = Date().addingTimeInterval(seconds)
        nextFire = fireDate
        let t = Timer(fire: fireDate, interval: 0, repeats: false) { [weak self] _ in self?.fire() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func fire() {
        let decision = decide?(Date()) ?? .notify
        lastSkip = decision == .notify ? nil : decision
        Log.write("reminder fired decision=\(decision)")
        if decision == .notify { onNotify?() }
        if decision != .skipPaused { schedule(in: interval) }
    }
}
