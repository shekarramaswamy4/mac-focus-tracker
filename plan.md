# Focus Tracker Menu Bar App — Engineering Plan

## 1) Define the focus model + detection rules
- Focus states: focused, distracted, grace (10s buffer to avoid flicker).
- Signals: active app bundle ID, active window title, active Chrome tab URL (via AppleScript; extension fallback).
- Rules config:
  - URL block list (default: twitter.com, instagram.com). All other URLs are allowed by default.
  - App block list (optional, user-configurable in preferences).
  - URL matching uses host-only regex patterns (configurable by user).
- Thresholds: start red ramp after grace; flash at 5 min; notify at 10 min; configurable.

## 2) UI/UX & state machine
- Menu bar dot: green when focused, red when distracted, progressively intensify red with elapsed distraction time.
- Flashing behavior: after 5 min, alternate red on/off at 1s cadence.
- Notification: after 10 min distracted, send a user notification.
- State transitions: focused -> distracted when signal indicates; distracted -> focused when back to focus.
- Smoothing: 10s grace window during app switches.

## 3) macOS app foundation
- App type: menu bar app (NSStatusItem) using AppKit for quick implementation.
- Timer loop: periodic polling (e.g. 1s) to update focus state & UI.
- Permissions:
  - Accessibility permission for active window title (if needed).
  - Notification permission for the 10 min alert.
- Launch at login: SMAppService (macOS 15+) and default-on.
- Persistence: UserDefaults for lists and thresholds.

## 4) Activity detection implementation
- Active app bundle ID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier.
- Window title (if needed): Accessibility API (AXUIElement) to get focused window title.
- Chrome tabs (required):
  - Primary: AppleScript query for URL of active tab in front Chrome window.
  - Fallback: Chrome extension with native messaging if AppleScript proves unreliable.
  - Non-Chrome apps are treated as focused by default.

## 5) Focus logic + escalation
- Track distractedStartAt timestamp (after grace).
- Compute distractedDuration = now - distractedStartAt.
- Map duration to red intensity (e.g. 0–300s => red 0.2 to 1.0).
- If duration >= 300s, start flashing timer.
- If duration >= 600s, post notification.
- When focused resumes, reset timers and UI to green.

## 6) Settings UI & configuration
- Small AppKit preferences window:
  - Block list of apps (bundle IDs).
  - Block list of URL regex patterns (default includes twitter.com, instagram.com).
  - Thresholds: grace time, flash delay, notification delay.
  - Regex tester for URLs and app names (evaluate a sample against current rules; show which rule matched).
- Import/export JSON (optional).

## 7) Observability + testing
- Logging of state transitions and detections (local log, configurable).
- Unit tests for timing logic (pure Swift functions).
- Manual QA checklist for common apps and browsers.

## 8) Packaging
- Sign + notarize for distribution.
- Build Release dmg or zip.
- Standard app with hidden Dock icon; menu bar only.
- Add onboarding that requests Accessibility and Notification permissions with a clear explanation.

## 9) Open questions
- None at this time.
