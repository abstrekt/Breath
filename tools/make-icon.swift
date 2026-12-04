// Draws the app icon (a white ring with a soft dot, like the menu bar icon, on a calm
// teal-to-indigo gradient) into Resources/AppIcon.icns and docs/images/icon.png.
// Run from the repo root: swiftc tools/make-icon.swift -o .build/make-icon && .build/make-icon
import AppKit

let iconset = URL(fileURLWithPath: ".build/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
try! FileManager.default.createDirectory(at: URL(fileURLWithPath: "docs/images"), withIntermediateDirectories: true)

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px)

    // Background: macOS-style rounded square.
    let inset = s * 0.1
    let rect = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
    let shape = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225)
    NSGradient(colors: [NSColor(red: 0.30, green: 0.78, blue: 0.76, alpha: 1),
                        NSColor(red: 0.27, green: 0.36, blue: 0.80, alpha: 1)])!.draw(in: shape, angle: -90)

    let c = NSPoint(x: s / 2, y: s / 2)
    // Soft glow behind the dot.
    let glowR = rect.width * 0.30
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.35), NSColor.white.withAlphaComponent(0)])!
        .draw(fromCenter: c, radius: 0, toCenter: c, radius: glowR, options: [])
    // Ring.
    let ringR = rect.width * 0.30
    let ring = NSBezierPath(ovalIn: NSRect(x: c.x - ringR, y: c.y - ringR, width: 2 * ringR, height: 2 * ringR))
    ring.lineWidth = max(1, rect.width * 0.045)
    NSColor.white.withAlphaComponent(0.95).setStroke()
    ring.stroke()
    // Dot (mid-breath size).
    let dotR = rect.width * 0.15
    NSColor.white.setFill()
    NSBezierPath(ovalIn: NSRect(x: c.x - dotR, y: c.y - dotR, width: 2 * dotR, height: 2 * dotR)).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try! render(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try! render(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
try! render(256).write(to: URL(fileURLWithPath: "docs/images/icon.png"))
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try! task.run(); task.waitUntilExit()
print("Resources/AppIcon.icns written")
