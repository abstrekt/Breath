import AppKit
import BreathCore
import SwiftUI

/// Test hooks, active only when Breath is launched with `-BreathDebug YES`.
/// Send a command from a shell with scripts/debug-send.sh "<command>". Commands:
///   start | stop | popover | fire (run the reminder check now) | notify (post the notification)
///   pressStart (run the notification Start handler) | snapshot | set <key>=<value>
///   probe (log the popover's segmented-control layouts for 3 s)
/// Snapshots and state go to ~/Library/Logs/Breath/snapshots/.
enum DebugCommands {
    static let name = Notification.Name("io.github.abstrekt.breath.debug")
    /// How many times the popover's SwiftUI body has run (to catch re-render storms).
    nonisolated(unsafe) static var popoverRenders = 0
    /// How many times the breathing bar's body has run (should be ~30 a second during a session).
    nonisolated(unsafe) static var barRenders = 0
    private static var observer: NSObjectProtocol?

    static func install(app: AppDelegate) {
        Log.write("debug commands on")
        observer = DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main) { note in
            guard let cmd = note.object as? String else { return }
            Log.write("debug command: \(cmd)")
            run(cmd, app: app)
        }
    }

    private static func run(_ cmd: String, app: AppDelegate) {
        let parts = cmd.split(separator: " ", maxSplits: 1).map(String.init)
        switch parts.first {
        case "start": app.startSession()
        case "stop": app.stopSession()
        case "popover": app.showPopover()
        case "fire": app.scheduler.fireNow()
        case "notify": app.notifier.postReminder()
        case "pressStart": app.notifier.onStart?()
        case "probe": probe(app: app)
        case "snapshot": MainActor.assumeIsolated { snapshot(app: app, tag: parts.count > 1 ? parts[1] : "snap") }
        case "set" where parts.count > 1: set(parts[1], app: app)
        default: Log.write("unknown debug command")
        }
    }

    private static func set(_ kv: String, app: AppDelegate) {
        let p = kv.split(separator: "=", maxSplits: 1).map(String.init)
        guard p.count == 2 else { return }
        let s = app.settings, v = p[1], i = Int(v) ?? 0, b = v == "1" || v == "true"
        switch p[0] {
        case "technique": if let t = Technique(rawValue: v) { s.technique = t }
        case "displayMode": if let m = DisplayMode(rawValue: v) { s.displayMode = m }
        case "lengthKind": if let k = LengthKind(rawValue: v) { s.lengthKind = k }
        case "lengthBreaths": s.lengthBreaths = i
        case "lengthMinutes": s.lengthMinutes = i
        case "continuousMode": s.continuousMode = b
        case "pauseTimer": s.pauseTimer = b
        case "quietEnabled": s.quietEnabled = b
        case "quietStart": s.quietStart = i
        case "quietEnd": s.quietEnd = i
        case "showInDock": s.showInDock = b
        case "startAtLogin": s.startAtLogin = b
        case "intervalValue": s.intervalValue = i
        default: Log.write("unknown setting \(p[0])")
        }
    }

    @MainActor private static func snapshot(app: AppDelegate, tag: String) {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Breath/snapshots")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func write(_ rep: NSBitmapImageRep?, _ file: String) {
            try? rep?.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent(file))
        }
        // AppKit bitmap cache: shows the real controls, but drops SwiftUI text in the vibrant popover.
        func save(_ view: NSView?, _ file: String) {
            guard let view, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            write(rep, file)
        }
        // SwiftUI renderer: draws text and shapes; AppKit-backed controls may come out as placeholders.
        @MainActor func render<V: View>(_ view: V, _ file: String) {
            let r = ImageRenderer(content: view)
            r.scale = 2
            if let cg = r.cgImage { write(NSBitmapImageRep(cgImage: cg), file) }
        }
        if app.popover.isShown { save(app.popover.contentViewController?.view, "\(tag)-popover.png") }
        render(app.popoverView.background(Color(nsColor: .windowBackgroundColor)), "\(tag)-popover-swiftui.png")
        if app.overlay.isVisible {
            render(OverlayCircleView(session: app.session, onStop: {}).background(Color.gray), "\(tag)-overlay.png")
        }
        if let img = app.iconView?.snapshotImage(), let tiff = img.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff) {
            try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent("\(tag)-icon.png"))
        }
        let st = app.session.state
        let info: [String: Any] = [
            "sessionRunning": app.session.isRunning,
            "popoverRenders": popoverRenders,
            "barRenders": barRenders,
            "phase": st?.phase.rawValue ?? "-",
            "scale": st?.scale ?? -1,
            "breath": st?.breathNumber ?? 0,
            "totalBreaths": app.session.totalBreaths ?? -1,
            "overlayVisible": app.overlay.isVisible,
            "displayMode": app.settings.displayMode.rawValue,
            "technique": app.settings.technique.rawValue,
            "nextFire": app.scheduler.nextFire?.description ?? "-",
            "lastSkip": app.scheduler.lastSkip.map { "\($0)" } ?? "-",
            "notificationAuth": app.notifier.authorization.rawValue,
            "loginItem": LoginItem.statusText,
            "activationPolicy": NSApp.activationPolicy().rawValue,
        ]
        let text = info.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: "\n")
        try? text.write(to: dir.appendingPathComponent("\(tag)-state.txt"), atomically: true, encoding: .utf8)
        Log.write("snapshot \(tag) saved")
    }

    /// Samples the popover's segmented controls every 50 ms for 3 s and logs each distinct layout.
    private static func probe(app: AppDelegate) {
        func segs(_ v: NSView) -> [NSSegmentedControl] {
            (v as? NSSegmentedControl).map { [$0] } ?? v.subviews.flatMap(segs)
        }
        var seen: [String: Int] = [:]
        var n = 0
        Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { t in
            n += 1
            if let root = app.popover.contentViewController?.view {
                let desc = segs(root).map { c in
                    let w = (0..<c.segmentCount).map { String(format: "%.0f", c.width(forSegment: $0)) }
                    return "x=\(Int(c.frame.minX)) w=\(Int(c.frame.width)) segs=\(w.joined(separator: ","))"
                }.joined(separator: " | ") + " popover=\(Int(app.popover.contentSize.width))x\(Int(app.popover.contentSize.height))"
                seen[desc, default: 0] += 1
            }
            if n >= 60 {
                t.invalidate()
                for (k, v) in seen { Log.write("probe \(v)x: \(k)") }
                Log.write("probe done renders=\(popoverRenders)")
            }
        }
    }
}
