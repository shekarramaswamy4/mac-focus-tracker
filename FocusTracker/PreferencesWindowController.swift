import AppKit

final class PreferencesWindowController: NSWindowController {
    init(settingsStore: SettingsStore) {
        let viewController = PreferencesViewController(settingsStore: settingsStore)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Focus Tracker Preferences"
        window.contentViewController = viewController
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        return nil
    }
}

private final class PreferencesViewController: NSViewController {
    private let settingsStore: SettingsStore

    private let urlPatternsTextView = EditableTextView()
    private let appPatternsTextView = EditableTextView()
    private let urlTestField = NSTextField()
    private let urlTestResult = NSTextField(labelWithString: "")
    private let appTestField = NSTextField()
    private let appTestResult = NSTextField(labelWithString: "")
    private let saveStatusLabel = NSTextField(labelWithString: "")

    init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func loadView() {
        view = NSView()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        loadSettings()
    }

    private func buildUI() {
        let titleLabel = NSTextField(labelWithString: "Rules")
        titleLabel.font = NSFont.systemFont(ofSize: 16, weight: .semibold)

        let urlLabel = NSTextField(labelWithString: "Blocked URL host regex patterns")
        urlLabel.font = NSFont.systemFont(ofSize: 13, weight: .medium)

        let appLabel = NSTextField(labelWithString: "Blocked app name regex patterns")
        appLabel.font = NSFont.systemFont(ofSize: 13, weight: .medium)

        let urlScrollView = makeTextScrollView(textView: urlPatternsTextView)
        let appScrollView = makeTextScrollView(textView: appPatternsTextView)

        let applyButton = NSButton(title: "Apply Changes", target: self, action: #selector(applyChanges))
        applyButton.bezelStyle = .rounded

        saveStatusLabel.textColor = .secondaryLabelColor

        let testerLabel = NSTextField(labelWithString: "Regex tester")
        testerLabel.font = NSFont.systemFont(ofSize: 16, weight: .semibold)

        let urlTestButton = NSButton(title: "Test URL", target: self, action: #selector(testUrl))
        let appTestButton = NSButton(title: "Test App Name", target: self, action: #selector(testApp))

        urlTestField.placeholderString = "https://twitter.com or twitter.com"
        appTestField.placeholderString = "App name (e.g., Slack)"

        urlTestResult.textColor = .secondaryLabelColor
        urlTestResult.maximumNumberOfLines = 0
        appTestResult.textColor = .secondaryLabelColor
        appTestResult.maximumNumberOfLines = 0

        let testerGrid = NSGridView(views: [
            [NSTextField(labelWithString: "URL/Host"), urlTestField, urlTestButton],
            [NSTextField(labelWithString: "App Name"), appTestField, appTestButton]
        ])
        testerGrid.rowSpacing = 8
        testerGrid.columnSpacing = 8
        testerGrid.column(at: 0).xPlacement = .trailing
        testerGrid.column(at: 1).xPlacement = .leading
        testerGrid.column(at: 1).width = 420

        let stack = NSStackView(views: [
            titleLabel,
            urlLabel,
            urlScrollView,
            appLabel,
            appScrollView,
            applyButton,
            saveStatusLabel,
            testerLabel,
            testerGrid,
            urlTestResult,
            appTestResult
        ])
        stack.orientation = .vertical
        stack.spacing = 10
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: view.bottomAnchor, constant: -20),
            urlScrollView.heightAnchor.constraint(equalToConstant: 120),
            appScrollView.heightAnchor.constraint(equalToConstant: 120)
        ])

        urlTestField.widthAnchor.constraint(greaterThanOrEqualToConstant: 420).isActive = true
        appTestField.widthAnchor.constraint(greaterThanOrEqualToConstant: 420).isActive = true
        urlTestField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        urlTestField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        appTestField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        appTestField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    private func makeTextScrollView(textView: NSTextView) -> NSScrollView {
        textView.isRichText = false
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.drawsBackground = true
        textView.backgroundColor = .textBackgroundColor
        textView.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CoreFoundation.CGFloat.greatestFiniteMagnitude, height: CoreFoundation.CGFloat.greatestFiniteMagnitude)
        textView.textContainerInset = NSSize(width: 6, height: 6)
        textView.textContainer?.containerSize = NSSize(width: CoreFoundation.CGFloat.greatestFiniteMagnitude, height: CoreFoundation.CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true

        let scrollView = NSScrollView()
        scrollView.borderType = .bezelBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = true
        scrollView.documentView = textView
        return scrollView
    }

    private func loadSettings() {
        urlPatternsTextView.string = settingsStore.blockedHostPatterns.joined(separator: "\n")
        appPatternsTextView.string = settingsStore.blockedAppPatterns.joined(separator: "\n")
    }

    @objc private func applyChanges() {
        let urlPatterns = parsePatterns(from: urlPatternsTextView.string)
        let appPatterns = parsePatterns(from: appPatternsTextView.string)

        settingsStore.setBlockedHostPatterns(urlPatterns)
        settingsStore.setBlockedAppPatterns(appPatterns)

        saveStatusLabel.stringValue = "Saved at \(formattedTime(Date()))."
    }

    @objc private func testUrl() {
        let input = urlTestField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else {
            urlTestResult.stringValue = "Enter a URL or host to test."
            return
        }

        let host = extractHost(from: input)
        let patterns = parsePatterns(from: urlPatternsTextView.string)
        let result = settingsStore.matchHost(host, patternsOverride: patterns)

        urlTestResult.stringValue = formatTestResult(
            label: "Host",
            subject: host,
            result: result
        )
    }

    @objc private func testApp() {
        let input = appTestField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else {
            appTestResult.stringValue = "Enter an app name to test."
            return
        }

        let patterns = parsePatterns(from: appPatternsTextView.string)
        let result = settingsStore.matchAppName(input, patternsOverride: patterns)

        appTestResult.stringValue = formatTestResult(
            label: "App",
            subject: input,
            result: result
        )
    }

    private func parsePatterns(from text: String) -> [String] {
        text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func extractHost(from input: String) -> String {
        if let url = URL(string: input), let host = url.host {
            return host.lowercased()
        }
        if let url = URL(string: "https://\(input)"), let host = url.host {
            return host.lowercased()
        }
        return input.lowercased()
    }

    private func formatTestResult(label: String, subject: String, result: SettingsStore.MatchResult) -> String {
        let verdict: String
        if let matched = result.matchedPattern {
            verdict = "Blocked by \(matched)"
        } else {
            verdict = "Allowed (no match)"
        }

        if result.invalidPatterns.isEmpty {
            return "\(label): \(subject) — \(verdict)"
        }

        let invalid = result.invalidPatterns.joined(separator: ", ")
        return "\(label): \(subject) — \(verdict) | Invalid: \(invalid)"
    }

    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}

private final class EditableTextView: NSTextView {
    override var acceptsFirstResponder: Bool {
        true
    }
}
