import Foundation

final class SettingsStore {
    static let shared = SettingsStore()

    private let defaults = UserDefaults.standard

    private let blockedHostKey = "blockedHostPatterns"
    private let blockedAppKey = "blockedAppPatterns"

    // Time before a distraction is considered "active" to avoid flicker on quick app switches.
    let graceSeconds: TimeInterval = 3.0
    // Duration for the red dot to ramp from low intensity to fully red.
    let rampSeconds: TimeInterval = 10.0
    // Time after which the dot starts flashing aggressively.
    let flashSeconds: TimeInterval = 5.0
    // Time after which a notification is posted if still distracted.
    let notifySeconds: TimeInterval = 60.0

    private init() {
        defaults.register(defaults: [
            blockedHostKey: ["(^|\\.)twitter\\.com$", "(^|\\.)instagram\\.com$"],
            blockedAppKey: []
        ])
    }

    var blockedHostPatterns: [String] {
        defaults.stringArray(forKey: blockedHostKey) ?? []
    }

    var blockedAppPatterns: [String] {
        defaults.stringArray(forKey: blockedAppKey) ?? []
    }

    func setBlockedHostPatterns(_ patterns: [String]) {
        defaults.set(patterns, forKey: blockedHostKey)
    }

    func setBlockedAppPatterns(_ patterns: [String]) {
        defaults.set(patterns, forKey: blockedAppKey)
    }

    struct MatchResult {
        let matchedPattern: String?
        let invalidPatterns: [String]
    }

    func matchHost(_ host: String, patternsOverride: [String]? = nil) -> MatchResult {
        let patterns = patternsOverride ?? blockedHostPatterns
        return matchFirst(text: host, patterns: patterns)
    }

    func matchAppName(_ appName: String, patternsOverride: [String]? = nil) -> MatchResult {
        let patterns = patternsOverride ?? blockedAppPatterns
        return matchFirst(text: appName, patterns: patterns)
    }

    private func matchFirst(text: String, patterns: [String]) -> MatchResult {
        let cleanedPatterns = patterns
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var compiled: [(String, NSRegularExpression)] = []
        var invalid: [String] = []

        for pattern in cleanedPatterns {
            do {
                let regex = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
                compiled.append((pattern, regex))
            } catch {
                invalid.append(pattern)
            }
        }

        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        for (pattern, regex) in compiled {
            if regex.firstMatch(in: text, options: [], range: range) != nil {
                return MatchResult(matchedPattern: pattern, invalidPatterns: invalid)
            }
        }

        return MatchResult(matchedPattern: nil, invalidPatterns: invalid)
    }
}
