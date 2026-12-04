import AppKit
import Combine
import BreathCore
import SwiftUI
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate {
    let settings = Settings()
    let session = Session()
    let notifier = Notifier()
    let scheduler = ReminderScheduler()
    let ui = UIState()
    private(set) lazy var overlay = OverlayWindowController(session: session)
    private(set) var statusItem: NSStatusItem!
    let popover = NSPopover()
    private var bag = Set<AnyCancellable>()
    private(set) var iconView: StatusIconView!

    func applicationDidFinishLaunching(_ note: Notification) {
        Log.write("launch \(Bundle.main.bundlePath)")
        applyDockPolicy()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            iconView = StatusIconView(frame: button.bounds)
            iconView.autoresizingMask = [.width, .height]
            button.addSubview(iconView)
            button.setAccessibilityLabel("Breath")
        }
        statusItem.button?.action = #selector(togglePopover)
        statusItem.button?.target = self

        popover.behavior = .transient
        let hosting = NSHostingController(rootView: popoverView)
        hosting.sizingOptions = [.preferredContentSize]  // popover grows/shrinks with its content
        popover.contentViewController = hosting

        session.onTick = { [weak self] state in self?.render(state) }
        overlay.onStop = { [weak self] in self?.stopSession() }

        notifier.setUp()
        notifier.onStart = { [weak self] in self?.startSession() }
        notifier.requestPermission()  // shows the system prompt once; no-op afterwards

        scheduler.decide = { [weak self] date in
            guard let self else { return .notify }
            return ReminderPolicy.decide(at: date, paused: self.settings.pauseTimer,
                                         sessionRunning: self.session.isRunning,
                                         quietHours: self.settings.quietHours)
        }
        scheduler.onNotify = { [weak self] in self?.notifier.postReminder() }
        scheduler.restart(interval: settings.reminderInterval, paused: settings.pauseTimer)

        observeSettings()
        syncLoginItemToggle()
        if UserDefaults.standard.bool(forKey: "BreathDebug") { DebugCommands.install(app: self) }
    }

    var popoverView: PopoverContentView {
        PopoverContentView(settings: settings, session: session.summary, scheduler: scheduler, notifier: notifier, ui: ui,
                           breath: session,
                           actions: AppActions(start: { [weak self] in self?.startSession() },
                                               stop: { [weak self] in self?.stopSession() },
                                               quit: { NSApp.terminate(nil) },
                                               allowNotifications: { [weak self] in self?.allowNotifications() }))
    }

    // MARK: Session

    func startSession() {
        // The popover stays open (if it is) so its breathing bar can be watched; it is transient,
        // so a click anywhere else still closes it.
        session.start(technique: settings.technique, length: settings.sessionLength)  // first tick shows the circle
    }

    func stopSession() { session.stop() }

    /// Called ~30 times a second while a session runs, and once with nil when it ends.
    private func render(_ state: BreathState?) {
        guard let state else {
            overlay.hide()
            setIcon(scale: nil)
            return
        }
        // The display mode can change mid-session.
        if settings.displayMode.showsCircle { if !overlay.isVisible { overlay.show() } } else { overlay.hide() }
        setIcon(scale: settings.displayMode.iconBreathes ? state.scale : nil)
    }

    private func setIcon(scale: Double?) { iconView?.setScale(scale) }

    // MARK: Popover, Dock, login

    @objc func togglePopover() {
        if popover.isShown { popover.performClose(nil); return }
        guard let button = statusItem.button else { return }
        notifier.refreshStatus()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        NSApp.activate(ignoringOtherApps: true)
    }

    func showPopover() { if !popover.isShown { togglePopover() } }

    private func applyDockPolicy() {
        NSApp.setActivationPolicy(settings.showInDock ? .regular : .accessory)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPopover()
        return false
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        let item = session.isRunning
            ? NSMenuItem(title: "Stop breathing", action: #selector(dockStop), keyEquivalent: "")
            : NSMenuItem(title: "Start breathing", action: #selector(dockStart), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }

    @objc private func dockStart() { startSession() }
    @objc private func dockStop() { stopSession() }

    private func syncLoginItemToggle() {
        // The system is the source of truth (the user can remove the login item in System Settings).
        let on = LoginItem.isEnabled
        if settings.startAtLogin != on { settings.startAtLogin = on }
    }

    private func allowNotifications() {
        if notifier.authorization == .notDetermined {
            notifier.requestPermission()
        } else if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=io.github.abstrekt.breath") {
            NSWorkspace.shared.open(url)
        }
    }

    private func observeSettings() {
        Publishers.CombineLatest(settings.$intervalValue, settings.$intervalUnit)
            .dropFirst()
            .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
            .sink { [weak self] _, _ in
                guard let self else { return }
                self.scheduler.restart(interval: self.settings.reminderInterval, paused: self.settings.pauseTimer)
            }
            .store(in: &bag)

        settings.$pauseTimer.dropFirst().removeDuplicates()
            .sink { [weak self] paused in self?.scheduler.setPaused(paused) }
            .store(in: &bag)

        settings.$showInDock.dropFirst().removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                // Switching policy re-lays out the menu bar, which leaves an open popover anchored to a
                // stale position (it ended up half above the screen). Close it, then reopen it fresh.
                let wasShown = self.popover.isShown
                self.popover.performClose(nil)
                self.applyDockPolicy()
                if wasShown {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.showPopover() }
                }
            }
            .store(in: &bag)

        settings.$startAtLogin.dropFirst().removeDuplicates()
            .sink { [weak self] on in
                guard let self, on != LoginItem.isEnabled else { return }
                self.ui.loginError = LoginItem.set(on)
                if LoginItem.statusText == "requiresApproval" {
                    self.ui.loginError = "Approve Breath in System Settings › General › Login Items."
                }
            }
            .store(in: &bag)
    }
}
