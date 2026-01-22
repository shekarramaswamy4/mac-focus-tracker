import AppKit
import UserNotifications

final class FocusMonitor {
    private let settingsStore: SettingsStore
    private let statusItemController: StatusItemController

    private var timer: Timer?
    private var graceStart: Date?
    private var distractedStart: Date?
    private var didNotify = false
    private var lastMatchedRule: String?

    private var loggedInvalidPatterns: Set<String> = []
    private var lastLogTime: Date?
    private var lastContextSignature: String?
    private let debug = true
    private var chromeAutomationAuthorized = false

    private let chromeBundleId = "com.google.Chrome"

    init(settingsStore: SettingsStore, statusItemController: StatusItemController) {
        self.settingsStore = settingsStore
        self.statusItemController = statusItemController
    }

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.tick()
        }
        tick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        let now = Date()
        let signal = currentDistractionSignal()

        if debug {
            logContextIfNeeded(signal: signal)
        }

        if signal.isDistracted {
            if signal.immediate {
                if distractedStart == nil {
                    distractedStart = now
                }
                graceStart = nil
            } else if distractedStart != nil {
                // Stay distracted.
            } else if let graceStart = graceStart {
                if now.timeIntervalSince(graceStart) >= settingsStore.graceSeconds {
                    distractedStart = graceStart
                    self.graceStart = nil
                }
            } else {
                graceStart = now
            }
        } else {
            graceStart = nil
            distractedStart = nil
            didNotify = false
        }

        let duration = distractedStart.map { now.timeIntervalSince($0) } ?? 0
        let isFocused = distractedStart == nil
        let isInGrace = isFocused && graceStart != nil
        let isFlashing = !isFocused && duration >= settingsStore.flashSeconds

        if isFocused {
            lastMatchedRule = nil
        } else if let matchedRule = signal.matchedRule {
            lastMatchedRule = matchedRule
        }

        if debug {
            logStateIfNeeded(now: now, signal: signal, duration: duration, isFocused: isFocused)
        }

        statusItemController.update(
            isFocused: isFocused,
            isInGrace: isInGrace,
            distractionDuration: duration,
            flashing: isFlashing,
            matchedRule: lastMatchedRule,
            rampSeconds: settingsStore.rampSeconds
        )

        if !isFocused && !didNotify && duration >= settingsStore.notifySeconds {
            postNotification(reason: lastMatchedRule)
            didNotify = true
        }
    }

    func hasChromeAutomationAccess() -> Bool {
        chromeAutomationAuthorized
    }

    func requestChromeAutomationAccess() {
        ensureChromeRunning()
        runChromeAutomationProbe()
    }

    private func currentDistractionSignal() -> DistractionSignal {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return DistractionSignal(isDistracted: false, matchedRule: nil, appName: "Unknown", bundleId: nil, host: nil, urlString: nil, immediate: false)
        }

        let appName = app.localizedName ?? "Unknown"
        let bundleId = app.bundleIdentifier
        let appMatch = settingsStore.matchAppName(appName)
        logInvalid(appMatch.invalidPatterns, context: "app")
        if let matched = appMatch.matchedPattern {
            return DistractionSignal(isDistracted: true, matchedRule: "App: \(matched)", appName: appName, bundleId: bundleId, host: nil, urlString: nil, immediate: false)
        }

        if bundleId == chromeBundleId {
            if let tabInfo = chromeActiveTabInfo() {
                let host = tabInfo.host
                let hostMatch = settingsStore.matchHost(host)
                logInvalid(hostMatch.invalidPatterns, context: "url")
                if let matched = hostMatch.matchedPattern {
                    return DistractionSignal(isDistracted: true, matchedRule: "URL: \(matched)", appName: appName, bundleId: bundleId, host: host, urlString: tabInfo.urlString, immediate: true)
                }
                return DistractionSignal(isDistracted: false, matchedRule: nil, appName: appName, bundleId: bundleId, host: host, urlString: tabInfo.urlString, immediate: false)
            }
        }

        return DistractionSignal(isDistracted: false, matchedRule: nil, appName: appName, bundleId: bundleId, host: nil, urlString: nil, immediate: false)
    }

    private func chromeActiveTabInfo() -> (host: String, urlString: String)? {
        guard isChromeRunning() else {
            if debug {
                print("Chrome is not running; skipping AppleScript.")
            }
            return nil
        }
        let scripts = chromeScripts(command: "return URL of active tab of front window")

        for script in scripts {
            let (result, errorInfo) = executeAppleScript(script)
            if let errorInfo = errorInfo {
                logAppleScriptError(errorInfo, script: script)
                if let errorNumber = errorInfo[NSAppleScript.errorNumber] as? Int {
                    if errorNumber == -1743 {
                        chromeAutomationAuthorized = false
                        return nil
                    }
                    if errorNumber == -600 {
                        if debug {
                            print("Chrome AppleScript error -600 (not running or not scriptable).")
                            logRunningChromeApps()
                        }
                        continue
                    }
                }
                return nil
            }

            chromeAutomationAuthorized = true

            guard let urlString = result?.stringValue, !urlString.isEmpty else {
                continue
            }

            guard let url = URL(string: urlString), let host = url.host?.lowercased() else {
                if debug {
                    print("Chrome URL parse failed: \(urlString)")
                }
                continue
            }

            return (host: host, urlString: urlString)
        }

        return nil
    }

    private func runChromeAutomationProbe() {
        guard isChromeRunning() else {
            if debug {
                print("Chrome is not running; skipping automation probe.")
            }
            return
        }
        let scripts = chromeScripts(command: "count windows")
        for script in scripts {
            let (_, errorInfo) = executeAppleScript(script)
            if let errorInfo = errorInfo {
                logAppleScriptError(errorInfo, script: script)
                if let errorNumber = errorInfo[NSAppleScript.errorNumber] as? Int, errorNumber == -600 {
                    continue
                }
                return
            }
            if debug {
                print("Chrome automation probe succeeded.")
            }
            return
        }
    }

    private func executeAppleScript(_ script: String) -> (NSAppleEventDescriptor?, NSDictionary?) {
        var errorInfo: NSDictionary?
        let appleScript = NSAppleScript(source: script)
        let result = appleScript?.executeAndReturnError(&errorInfo)
        return (result, errorInfo)
    }

    private func chromeScripts(command: String) -> [String] {
        var scripts: [String] = [
            "tell application id \"\(chromeBundleId)\" to \(command)",
            "tell application \"Google Chrome\" to \(command)"
        ]

        if let chromeApp = runningChromeApp() {
            if let appName = chromeApp.localizedName {
                let safeName = appName.replacingOccurrences(of: "\"", with: "\\\"")
                scripts.append("tell application \"\(safeName)\" to \(command)")
            }

            if let bundleURL = chromeApp.bundleURL {
                let path = bundleURL.path.replacingOccurrences(of: "\"", with: "\\\"")
                let pathScript = """
                set chromeApp to (POSIX file \"\(path)\") as alias
                tell application chromeApp to \(command)
                """
                scripts.append(pathScript)
            }
        }

        return scripts
    }

    private func runningChromeApp() -> NSRunningApplication? {
        if let app = NSRunningApplication.runningApplications(withBundleIdentifier: chromeBundleId).first {
            return app
        }
        return NSWorkspace.shared.runningApplications.first { app in
            guard let name = app.localizedName?.lowercased() else { return false }
            return name.contains("chrome")
        }
    }

    private func postNotification(reason: String?) {
        let content = UNMutableNotificationContent()
        content.title = "Focus Tracker"
        if let reason = reason {
            content.body = "Distracted for 10 minutes (\(reason))."
        } else {
            content.body = "Distracted for 10 minutes."
        }

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    private func logInvalid(_ patterns: [String], context: String) {
        for pattern in patterns where !loggedInvalidPatterns.contains(pattern) {
            loggedInvalidPatterns.insert(pattern)
            print("Invalid \(context) regex pattern: \(pattern)")
        }
    }

    private func logStateIfNeeded(now: Date, signal: DistractionSignal, duration: TimeInterval, isFocused: Bool) {
        let interval: TimeInterval = 5
        if let lastLogTime = lastLogTime, now.timeIntervalSince(lastLogTime) < interval {
            return
        }

        lastLogTime = now
        let bundleText = signal.bundleId ?? "nil"
        let hostText = signal.host ?? "nil"
        let urlText = signal.urlString ?? "nil"
        let ruleText = signal.matchedRule ?? "nil"
        let stateText = isFocused ? "focused" : "distracted"
        print("FocusMonitor tick: state=\(stateText) app=\(signal.appName) bundle=\(bundleText) host=\(hostText) url=\(urlText) rule=\(ruleText) duration=\(Int(duration))s")
    }

    private func logContextIfNeeded(signal: DistractionSignal) {
        let signature = "\(signal.appName)|\(signal.bundleId ?? "")|\(signal.urlString ?? "")"
        if signature == lastContextSignature {
            return
        }
        lastContextSignature = signature
        let bundleText = signal.bundleId ?? "nil"
        let urlText = signal.urlString ?? "nil"
        print("Focus context changed: app=\(signal.appName) bundle=\(bundleText) url=\(urlText)")
    }

    private func isChromeRunning() -> Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == chromeBundleId }
    }

    private func ensureChromeRunning() {
        guard !isChromeRunning() else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/Applications/Google Chrome.app"), configuration: configuration) { _, error in
            if let error = error {
                print("Failed to launch Chrome: \(error)")
            } else if self.debug {
                print("Launched Chrome to request automation access.")
            }
        }
    }

    private func logRunningChromeApps() {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: chromeBundleId)
        let descriptions = apps.map { app -> String in
            let name = app.localizedName ?? "Unknown"
            return "\(name) pid=\(app.processIdentifier) terminated=\(app.isTerminated)"
        }
        if descriptions.isEmpty {
            print("No running Chrome apps found for bundle id \(chromeBundleId).")
        } else {
            print("Running Chrome apps: \(descriptions.joined(separator: ", "))")
        }
    }

    private func logAppleScriptError(_ errorInfo: NSDictionary, script: String) {
        print("AppleScript raw error: \(errorInfo)")
        let errorNumber = errorInfo[NSAppleScript.errorNumber] as? Int
        let errorMessage = errorInfo[NSAppleScript.errorMessage] as? String
        let errorBrief = errorInfo[NSAppleScript.errorBriefMessage] as? String
        let errorApp = errorInfo[NSAppleScript.errorAppName] as? String
        let errorRange = errorInfo[NSAppleScript.errorRange] as? NSRange
        let rangeText = errorRange.map { "\($0.location),\($0.length)" } ?? "nil"
        let lineColumn = errorRange.map { lineAndColumn(for: $0, in: script) }
        let lineText = lineColumn.map { "line \($0.line), col \($0.column)" } ?? "unknown"
        let numberText = errorNumber.map(String.init) ?? "nil"
        print("AppleScript error: app=\(errorApp ?? "nil") code=\(numberText) range=\(rangeText) (\(lineText)) brief=\(errorBrief ?? "nil") message=\(errorMessage ?? "nil")")
    }

    private func lineAndColumn(for range: NSRange, in script: String) -> (line: Int, column: Int) {
        let nsScript = script as NSString
        let location = min(range.location, nsScript.length)
        let prefix = nsScript.substring(to: location)
        let lines = prefix.split(separator: "\n", omittingEmptySubsequences: false)
        let line = max(1, lines.count)
        let column = (lines.last?.count ?? 0) + 1
        return (line: line, column: column)
    }
}

private struct DistractionSignal {
    let isDistracted: Bool
    let matchedRule: String?
    let appName: String
    let bundleId: String?
    let host: String?
    let urlString: String?
    let immediate: Bool
}
