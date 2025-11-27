/// SysctlModels.swift
/// Core data models for representing sysctl entries.
///
/// `SysctlEntry` is the primary model used throughout the app to represent a sysctl
/// key/value pair. It is lightweight, `Identifiable`, and `Hashable` to integrate
/// smoothly with SwiftUI lists and selection.
//

import Foundation

/// Represents a single sysctl variable.
///
/// - Parameters:
///   - id: A stable, unique identifier for SwiftUI diffing.
///   - name: The full sysctl key (e.g. `kern.maxfiles`).
///   - value: The current value as a string.
///
/// The `category` computed property exposes the top-level component of the key
/// to support high-level grouping in the outline view.
struct SysctlEntry: Identifiable, Hashable {
    let id = UUID() // Stable identity for SwiftUI lists
    let name: String // Full sysctl key
    let value: String // Current value as displayed/read

    /// Returns the first component of the key for high-level grouping (e.g. `kern`).
    var category: String {
        if let first = name.split(separator: ".").first {
            return String(first)
        }
        return "misc"
    }
}
