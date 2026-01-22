import AppKit
import Security
import ServiceManagement
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItemController: StatusItemController?
    private var focusMonitor: FocusMonitor?
    private var preferencesWindowController: PreferencesWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        print("AppDelegate didFinishLaunching")
        let bundleId = Bundle.main.bundleIdentifier ?? "nil"
        let appleEventsDescription = Bundle.main.object(forInfoDictionaryKey: "NSAppleEventsUsageDescription") ?? "nil"
        print("Bundle id: \(bundleId) NSAppleEventsUsageDescription: \(appleEventsDescription)")
        logEntitlements()
        NSApp.setActivationPolicy(.accessory)

        let settingsStore = SettingsStore.shared
        let statusController = StatusItemController()
        let preferencesController = PreferencesWindowController(settingsStore: settingsStore)

        statusController.configureMenu(
            preferencesHandler: { [weak self] in self?.showPreferences() },
            quitHandler: { NSApp.terminate(nil) },
            automationAccessProvider: { [weak self] in
                self?.focusMonitor?.hasChromeAutomationAccess() ?? false
            },
            requestAccessHandler: { [weak self] in
                self?.focusMonitor?.requestChromeAutomationAccess()
            }
        )

        statusItemController = statusController
        preferencesWindowController = preferencesController

        focusMonitor = FocusMonitor(settingsStore: settingsStore, statusItemController: statusController)
        focusMonitor?.start()
        print("FocusMonitor started")

        requestNotificationPermission()
        registerLoginItemIfNeeded()
    }

    private func showPreferences() {
        preferencesWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func registerLoginItemIfNeeded() {
        if #available(macOS 13.0, *) {
            switch SMAppService.mainApp.status {
            case .enabled:
                break
            case .requiresApproval, .notRegistered:
                do {
                    try SMAppService.mainApp.register()
                } catch {
                    print("Login item registration failed: \(error)")
                }
            @unknown default:
                break
            }
        }
    }

    private func logEntitlements() {
        guard let task = SecTaskCreateFromSelf(nil) else {
            print("Unable to create SecTask for entitlements.")
            return
        }
        let keys = [
            "com.apple.security.app-sandbox",
            "com.apple.security.automation.apple-events",
            "com.apple.security.scripting-targets"
        ]
        for key in keys {
            let value = SecTaskCopyValueForEntitlement(task, key as CFString, nil)
            print("Entitlement \(key): \(value ?? "nil" as CFTypeRef)")
        }
    }
}
