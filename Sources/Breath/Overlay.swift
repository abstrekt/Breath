import AppKit
import BreathCore
import SwiftUI

/// The big breathing circle in the middle of the screen. Click it to stop the session.
struct OverlayCircleView: View {
    @ObservedObject var session: Session
    var onStop: () -> Void
    @State private var hovered = false

    static let side: CGFloat = 380
    private let minD: CGFloat = 110
    private let maxD: CGFloat = 340

    var body: some View {
        let s = session.state
        let d = minD + (maxD - minD) * CGFloat(s?.scale ?? 0)
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(red: 0.55, green: 0.85, blue: 0.95).opacity(0.85),
                                              Color(red: 0.20, green: 0.45, blue: 0.80).opacity(0.75)],
                                     center: .center, startRadius: 0, endRadius: d / 2))
                .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 2))
                .frame(width: d, height: d)
                .shadow(color: .black.opacity(0.25), radius: 12)
            VStack(spacing: 4) {
                Text(hovered ? "Stop" : (s?.phase.label ?? ""))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                if !hovered, let s {
                    Text("\(s.secondsLeftInPhase)")
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .opacity(0.8)
                }
            }
            .foregroundStyle(.white)
            .shadow(radius: 2)
        }
        .frame(width: Self.side, height: Self.side)
        .contentShape(Circle().size(width: d, height: d)
            .offset(x: (Self.side - d) / 2, y: (Self.side - d) / 2))
        .onHover { hovered = $0 }
        .onTapGesture { onStop() }
        .help("Click to stop")
    }
}

/// A transparent, borderless window that floats above other windows on every Space.
final class OverlayWindowController {
    private var panel: NSPanel?
    private let session: Session
    var onStop: (() -> Void)?

    init(session: Session) { self.session = session }

    var isVisible: Bool { panel?.isVisible ?? false }
    var contentView: NSView? { panel?.contentView }

    func show() {
        if panel == nil {
            let side = OverlayCircleView.side
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: side, height: side),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            p.isReleasedWhenClosed = false
            p.hidesOnDeactivate = false
            p.contentView = NSHostingView(rootView: OverlayCircleView(session: session) { [weak self] in
                self?.onStop?()
            })
            panel = p
        }
        guard let panel else { return }
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        if let f = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: f.midX - panel.frame.width / 2, y: f.midY - panel.frame.height / 2))
        }
        panel.orderFrontRegardless()
        Log.write("overlay shown")
    }

    func hide() {
        guard let panel, panel.isVisible else { return }
        panel.orderOut(nil)
        Log.write("overlay hidden")
    }
}
