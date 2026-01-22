# Progress

## 2025-01-19
- Created an AppKit-based menu bar app skeleton with a manual Xcode project file and minimal sources.
- Implemented focus detection (frontmost app + Chrome tab host via AppleScript), grace timing, red ramp, flashing, and 10-minute notification.
- Added an AppKit preferences window with regex editing and a URL/app name tester that reports matched rules.

Trade-offs and decisions:
- Generated the `.xcodeproj` by hand because `xcodegen` is not installed; this keeps dependencies minimal but makes edits to the project file more manual.
- AppleScript is the primary Chrome URL detector; this is lightweight but can be brittle if Chrome’s scripting changes.
- Preferences use multiline text views instead of custom list controls to keep the UI simple while still allowing regex testing.

## 2025-01-19 (follow-up)
- Switched the status item to use `NSStatusItem.squareLength` and a larger dot (16pt) to improve menu bar visibility on macOS 15.

## 2025-01-19 (debug)
- Added debug logging in app launch and focus monitor ticks, plus a text fallback (F/D) in the status item to verify menu bar rendering.

## 2025-01-19 (entrypoint)
- Added an explicit `main.swift` entrypoint (AppKit run loop) and removed `@main` to rule out entrypoint misconfiguration.

## 2025-01-19 (behavior + UI)
- Bypassed the grace timer for matched bad Chrome tabs so the status dot turns red immediately for testing.
- Widened the preferences window and expanded the regex tester fields for better visibility.

## 2025-01-19 (debug context logs)
- Added logging on focus context changes (app name, bundle ID, and Chrome URL) to help debug detection.
- Expanded tick logs to include the current Chrome URL string.

## 2025-01-19 (prefs layout fix)
- Replaced the unsupported `.fill` grid placement and added minimum widths to the regex tester fields to avoid layout issues.

## 2025-01-19 (plist debug)
- Added runtime logging for bundle ID and NSAppleEventsUsageDescription to confirm Info.plist is loaded in the built app.

## 2025-01-19 (automation access menu)
- Added a "Request Chrome Access" menu item that reflects current automation permission status and triggers the AppleScript prompt when clicked.

## 2025-01-19 (build fix)
- Fixed StatusItemController initializer to call super.init() after making it an NSObject subclass for menu delegation.

## 2025-01-19 (automation entitlements)
- Added an entitlements file with `com.apple.security.automation.apple-events` and enabled App Sandbox to ensure the Apple Events permission prompt appears.

## 2025-01-19 (Chrome not running)
- Added checks and a launch path for Chrome to avoid AppleScript -600 errors when Chrome isn’t running.

## 2025-01-19 (AppleScript -600 debugging)
- Switched AppleScript to target Chrome by bundle identifier and added logging for running Chrome processes when -600 occurs.
- The “Request Chrome Access” action now triggers an activated AppleScript call to maximize the chance of showing the automation prompt.

## 2025-01-19 (compile fix)
- Fixed string interpolation escaping in Chrome process logging.

## 2025-01-19 (AppleScript error diagnostics)
- Added structured logging for AppleScript errors (app, code, range, line/column, and messages) to align with the debugging checklist.

## 2025-01-19 (automation probe)
- Replaced the access request flow with a simple AppleScript probe (count windows) and removed the activate line to avoid -600 errors.

## 2025-01-19 (AppleScript fallback)
- Added a two-pass AppleScript strategy (bundle ID then name) for both URL fetch and access probe to reduce -600 errors.

## 2025-01-19 (raw AppleScript error)
- Added raw AppleScript error dictionary logging to aid troubleshooting.

## 2025-01-19 (AppleScript targeting fallback)
- Added AppleScript targeting via the running app’s localized name and bundle URL (as alias) to handle cases where id/name resolution returns -600.

## 2025-01-19 (scripting targets entitlement)
- Added `com.apple.security.scripting-targets` for Chrome to explicitly allow Apple Events from the sandbox.

## 2025-01-19 (entitlements logging)
- Added runtime logging for key entitlements (sandbox, automation apple-events, scripting-targets) to verify code signing configuration.

## 2025-01-19 (disable sandbox for Apple Events)
- Disabled App Sandbox and removed the sandbox entitlement to test whether sandboxing is causing the -10004 privilege violation.

## 2025-01-19 (prefs paste)
- Explicitly enabled editing, selection, and undo on the blocklist text views to support copy/paste.

## 2025-01-19 (prefs text view)
- Replaced the blocklist NSTextView instances with a first-responder-capable subclass and ensured the scroll views/text views are fully editable/selectable with standard background styling.

## 2025-01-19 (prefs selection + flash timing)
- Adjusted text view/scroll view configuration to ensure the blocklist text areas accept focus and allow selection/copy/paste.
- Set the red ramp and flash threshold to 30 seconds and wired ramp timing into the status item renderer.

## 2025-01-19 (timing comments)
- Documented what grace, ramp, flash, and notify timing constants control.

## 2025-01-19 (grace indicator)
- Added a light red/amber tint during the grace period to indicate a pending distraction.

## 2025-01-19 (flash rate)
- Increased flashing rate to 4 Hz (0.125s on / 0.125s off).

## 2025-01-19 (flash rate)
- Adjusted flashing rate to 2 Hz (0.25s on / 0.25s off).

## 2025-01-19 (flash visibility)
- Increased the tick rate to 4x/second so 2 Hz flashing is actually visible.
- Restored flash and notification thresholds to 30s and 10 min per spec.
