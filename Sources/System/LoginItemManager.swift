import Foundation
import ServiceManagement

public enum LoginItemManager {
    public static var status: SMAppService.Status { SMAppService.mainApp.status }

    // requiresApproval still means registered (also after consent is revoked).
    // Keep cancellation available; opening Settings is a separate pending action.
    static func shouldRegister(for status: SMAppService.Status) throws -> Bool {
        switch status {
        case .notRegistered: return true
        case .enabled, .requiresApproval: return false
        case .notFound: throw LoginItemError.unavailable
        @unknown default: throw LoginItemError.unavailable
        }
    }

    public static func toggle() throws {
        if try shouldRegister(for: status) {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

private enum LoginItemError: LocalizedError {
    case unavailable
    var errorDescription: String? {
        "ServiceManagement no encuentra ThermoBar. Abre la aplicación desde su ubicación de instalación."
    }
}
