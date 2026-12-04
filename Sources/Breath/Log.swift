import Foundation
import os

/// Logs to the unified log (subsystem io.github.abstrekt.breath). Read with:
///   log show --predicate 'subsystem == "io.github.abstrekt.breath"' --last 10m
/// When launched with `-BreathDebug YES`, also appends to ~/Library/Logs/Breath/debug.log.
enum Log {
    private static let logger = Logger(subsystem: "io.github.abstrekt.breath", category: "app")
    static var debugFile: URL? = {
        guard UserDefaults.standard.bool(forKey: "BreathDebug") else { return nil }
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Breath")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("debug.log")
    }()

    static func write(_ message: String) {
        logger.log("\(message, privacy: .public)")
        guard let url = debugFile else { return }
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile()
            h.write(line.data(using: .utf8)!)
            try? h.close()
        } else {
            try? line.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
