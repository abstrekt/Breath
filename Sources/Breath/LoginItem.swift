import Foundation
import ServiceManagement

/// Start at login via SMAppService.mainApp (macOS 13+): registers this app bundle as a login item.
/// It shows in System Settings › General › Login Items.
enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static var statusText: String {
        switch SMAppService.mainApp.status {
        case .enabled: return "enabled"
        case .notRegistered: return "notRegistered"
        case .requiresApproval: return "requiresApproval"
        case .notFound: return "notFound"
        @unknown default: return "unknown"
        }
    }

    /// Returns an error message, or nil on success.
    @discardableResult
    static func set(_ on: Bool) -> String? {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            Log.write("login item \(on ? "register" : "unregister") ok, status=\(statusText)")
            return nil
        } catch {
            Log.write("login item \(on ? "register" : "unregister") failed: \(error), status=\(statusText)")
            return error.localizedDescription
        }
    }
}
