import Foundation
import ServiceManagement

public enum LaunchAtLogin {
    public static func setEnabled(_ enabled: Bool) throws {
        let service = SMAppService.mainApp
        if enabled {
            if service.status == .enabled { return }
            try service.register()
        } else {
            if service.status == .notRegistered { return }
            try service.unregister()
        }
    }

    public static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    public static func syncFromSettings(_ settings: SettingsStore = .shared) {
        do {
            try setEnabled(settings.launchAtLogin)
        } catch {
            settings.launchAtLogin = isEnabled
        }
    }
}