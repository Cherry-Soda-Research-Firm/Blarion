// Blarion — sysctl Browser for macOS

## Requirements
- macOS 11+
- Xcode 26.1+ (Swift 6) recommended
- Verified on macOS 26

## Usage
To use Blarion, launch the app and wait for it to load sysctl variables. Use the search field to filter by key or value. Browse categories in the sidebar and select individual sysctl entries to view or edit their values.

## Operating (How to Use)
1. Launch Blarion on macOS and wait for the initial load to complete.
2. Use the sidebar search to filter by key name or current value (debounced, case-insensitive).
3. Browse categories in the outline; selecting a node scopes the middle list to that subtree.
4. Select a sysctl entry to open the editor pane.
5. Click Revert to read a fresh value from the system, or Save to write your change.
6. If a write fails due to permissions, enable Administrator Mode in the sidebar and try again.
7. Use Reload to refresh entries from the system.
8. Export your configuration as `key=value` lines, and re-apply later with Import.
9. Switch themes from the toolbar (paint palette icon) to adjust color and typography.

> Caution: Changing sysctl values can affect system behavior and stability. Understand each key before saving changes.

## Build & Run
Open the project in Xcode and run the `Blarion` scheme. You can also build and run from the command line using `xcodebuild`.

## Compiling / Building
- Prerequisites:
  - Xcode 26.1+ (Swift 6)
  - macOS (Apple Silicon or Intel)

### Build in Xcode
1. Open the project in Xcode.
2. Select the macOS scheme "Blarion".
3. Product > Build (⌘B) and then Run (⌘R).

### Build from the command line
