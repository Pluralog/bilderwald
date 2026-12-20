# Bilderwald – rules for coding assistants

- Children's app (Kids category, ages 3–6). Read `README.md` (and, if present locally, the concept in `Resources/`) before changing behaviour.
- Code, comments, identifiers, file names, JSON keys and scripts: English. UI texts: German, via `Localizable.xcstrings`
  (write German string literals in SwiftUI; never hard-code UI text with `verbatim:` unless it is content data).
- No third-party libraries or SDKs, no network access (`URLSession`, web views), no analytics, no notifications,
  no tracking. Check before every release that none were added.
- Purchases, links and settings only behind the parental gate (`ParentsArea`).
- No points, timers, error sounds or reward loops for children. Large tap targets, no multi-finger gestures.
- Respect "Reduce Motion" (`accessibilityReduceMotion`).
- Content belongs in `Bilderwald/Content/` (JSON + photos), not in code. Keep photo credits complete.
- Build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Bilderwald.xcodeproj -scheme Bilderwald -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build`
