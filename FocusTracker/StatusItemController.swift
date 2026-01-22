import AppKit

final class StatusItemController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let dotDiameter: CGFloat = 16
    private let debug = true
    private var chromeAccessItem: NSMenuItem?
    private var automationAccessProvider: (() -> Bool)?
    private var requestAccessHandler: (() -> Void)?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        statusItem.isVisible = true
        statusItem.button?.image = makeDotImage(color: .systemGreen, diameter: dotDiameter, visible: true)
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.imageScaling = .scaleProportionallyUpOrDown
        statusItem.button?.toolTip = "Focused"
        if debug {
            print("StatusItemController init; button exists: \(statusItem.button != nil)")
            statusItem.button?.title = "F"
        }
    }

    func configureMenu(
        preferencesHandler: @escaping () -> Void,
        quitHandler: @escaping () -> Void,
        automationAccessProvider: @escaping () -> Bool,
        requestAccessHandler: @escaping () -> Void
    ) {
        let menu = NSMenu()
        menu.delegate = self

        let chromeAccessItem = NSMenuItem(title: "Request Chrome Access", action: #selector(requestChromeAccess), keyEquivalent: "")
        chromeAccessItem.target = self
        chromeAccessItem.state = automationAccessProvider() ? .on : .off
        menu.addItem(chromeAccessItem)
        self.chromeAccessItem = chromeAccessItem
        self.automationAccessProvider = automationAccessProvider
        self.requestAccessHandler = requestAccessHandler

        menu.addItem(.separator())

        let preferencesItem = NSMenuItem(title: "Preferences...", action: #selector(openPreferences), keyEquivalent: ",")
        preferencesItem.target = self
        menu.addItem(preferencesItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Focus Tracker", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu

        self.preferencesHandler = preferencesHandler
        self.quitHandler = quitHandler
    }

    func update(isFocused: Bool, isInGrace: Bool, distractionDuration: TimeInterval, flashing: Bool, matchedRule: String?, rampSeconds: TimeInterval) {
        let image: NSImage
        let tooltip: String

        if isFocused {
            if isInGrace {
                let graceColor = NSColor(calibratedRed: 1.0, green: 0.85, blue: 0.55, alpha: 1.0)
                image = makeDotImage(color: graceColor, diameter: dotDiameter, visible: true)
                tooltip = "Grace period"
            } else {
                image = makeDotImage(color: .systemGreen, diameter: dotDiameter, visible: true)
                tooltip = "Focused"
            }
        } else {
            let divisor = max(1.0, rampSeconds)
            let intensity = max(0.2, min(1.0, distractionDuration / divisor))
            let color = NSColor(calibratedRed: 1.0, green: 1.0 - intensity, blue: 1.0 - intensity, alpha: 1.0)
            let isVisible = !flashing || shouldShowFlash
            image = makeDotImage(color: color, diameter: dotDiameter, visible: isVisible)
            let reasonText = matchedRule.map { " (\($0))" } ?? ""
            tooltip = "Distracted\(reasonText)"
        }

        statusItem.button?.image = image
        statusItem.button?.toolTip = tooltip
        if debug {
            statusItem.button?.title = isFocused ? "F" : "D"
        }
    }

    private var preferencesHandler: (() -> Void)?
    private var quitHandler: (() -> Void)?

    @objc private func openPreferences() {
        preferencesHandler?()
    }

    @objc private func quitApp() {
        quitHandler?()
    }

    @objc private func requestChromeAccess() {
        requestAccessHandler?()
        updateChromeAccessState()
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateChromeAccessState()
    }

    private func updateChromeAccessState() {
        guard let chromeAccessItem = chromeAccessItem else { return }
        let hasAccess = automationAccessProvider?() ?? false
        chromeAccessItem.state = hasAccess ? .on : .off
    }

    private var shouldShowFlash: Bool {
        let phase = Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 0.5)
        return phase < 0.25
    }

    private func makeDotImage(color: NSColor, diameter: CGFloat, visible: Bool) -> NSImage {
        let size = NSSize(width: diameter, height: diameter)
        let image = NSImage(size: size)
        image.isTemplate = false

        image.lockFocus()
        let rect = NSRect(origin: .zero, size: size)
        NSColor.clear.setFill()
        rect.fill()

        if visible {
            color.setFill()
            let path = NSBezierPath(ovalIn: rect)
            path.fill()
        }
        image.unlockFocus()

        return image
    }
}
