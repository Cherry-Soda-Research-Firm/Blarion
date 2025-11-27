/// SysctlViewModel.swift
/// View model for Blarion's sysctl browser. Owns the app's state and coordinates
/// loading, searching, hierarchy building, and read/write operations.
//

//
//  SysctlViewModel.swift
//  Blarion
//
//  Created by jon on 11/27/25.
//

import Foundation
import Combine
import UniformTypeIdentifiers

/// The primary observable view model for the sysctl browser UI.
///
/// - Note: This type is `@MainActor` because it publishes state consumed by SwiftUI.
@MainActor
final class SysctlViewModel: ObservableObject {
    /// The current list of entries shown in the middle list, after search filtering.
    @Published var entries: [SysctlEntry] = []
    /// User-provided search text; debounced and used to filter `entries`.
    @Published var searchText: String = ""
    /// When true, write operations request elevated privileges.
    @Published var administratorMode: Bool = false
    /// A user-presentable error message, shown via an alert.
    @Published var errorMessage: String? = nil
    /// Indicates an in-flight load operation; drives the loading overlay.
    @Published var isLoading: Bool = false

    private let service: SysctlServicing
    private var allEntries: [SysctlEntry] = []
    private var cancellables: Set<AnyCancellable> = []

    /// Immutable node used to build the hierarchical outline in the sidebar.
    struct SysctlNode: Identifiable, Hashable {
        let id = UUID()
        let name: String
        var children: [SysctlNode] = []
        var entries: [SysctlEntry] = []
    }

    @Published var rootNodes: [SysctlNode] = []

    /// Initializes the view model with a service. Triggers an initial load asynchronously.
    init(service: SysctlServicing? = nil) {
        self.service = service ?? SysctlService.shared
        // Set up search pipeline immediately (does not publish yet)
        self.setupSearch()
        // Defer loading work to the next run loop on the main actor to avoid publishing during init/view updates
        Task { [weak self] in
            await self?.load()
        }
    }

    /// Loads all sysctl entries using the service, off the main thread, and
    /// publishes the results. Also builds the hierarchy for the outline view.
    func load() async {
#if os(macOS)
        // Yield once to avoid publishing while SwiftUI is updating the view tree.
        // Yield once to ensure we don't publish while SwiftUI is still updating the view tree.
        await Task.yield()
        // Begin loading
        self.isLoading = true
        nonisolated(unsafe) let service = self.service
        // Perform the expensive list on a background thread
        let list = await withCheckedContinuation { (continuation: CheckedContinuation<[SysctlEntry], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = service.listAll()
                continuation.resume(returning: result)
            }
        }
        // Build hierarchy off the main thread then publish
        let built = await withCheckedContinuation { (continuation: CheckedContinuation<[SysctlNode], Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let nodes = SysctlViewModel.buildHierarchy(from: list)
                continuation.resume(returning: nodes)
            }
        }
        await MainActor.run {
            self.allEntries = list
            self.entries = list
            self.rootNodes = built
            self.isLoading = false
        }
#else
        self.allEntries = []
        self.entries = []
        self.rootNodes = []
#endif
    }

    /// Sets up a debounced Combine pipeline to filter entries based on `searchText`.
    private func setupSearch() {
        $searchText
            .debounce(for: .milliseconds(250), scheduler: DispatchQueue.main)
            .removeDuplicates()
            // Compute filtered results on the main thread-safe capture; return arrays
            .map { [weak self] text -> [SysctlEntry] in
                guard let self else { return [] }
                if text.isEmpty {
                    return self.allEntries
                } else {
                    let t = text.lowercased()
                    return self.allEntries.filter { $0.name.lowercased().contains(t) || $0.value.lowercased().contains(t) }
                }
            }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] filtered in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    // Defer state changes to the next run loop to avoid publishing during view updates
                    await Task.yield()
                    self.entries = filtered
                    self.rebuildHierarchyForCurrentEntries()
                }
            }
            .store(in: &cancellables)
    }

    /// Rebuilds the outline hierarchy based on the current `entries` on a background queue.
    private func rebuildHierarchyForCurrentEntries() {
        let current = self.entries
        DispatchQueue.global(qos: .userInitiated).async {
            let nodes = SysctlViewModel.buildHierarchy(from: current)
            Task { @MainActor [weak self] in
                guard let self else { return }
                // Ensure we publish on a clean turn of the run loop
                await Task.yield()
                self.rootNodes = nodes
            }
        }
    }

    /// Constructs a tree of `SysctlNode` from a flat list of entries by splitting keys on '.'
    private nonisolated static func buildHierarchy(from entries: [SysctlEntry]) -> [SysctlNode] {
        // Build a tree grouping by dot-separated components
        struct MutableNode {
            var name: String
            var children: [String: MutableNode] = [:]
            var entries: [SysctlEntry] = []
        }
        var roots: [String: MutableNode] = [:]
        for e in entries {
            let parts = e.name.split(separator: ".").map(String.init)
            guard let first = parts.first else { continue }
            var node = roots[first] ?? MutableNode(name: first)
            if parts.count == 1 {
                node.entries.append(e)
                roots[first] = node
                continue
            }
            var current = node
            for part in parts.dropFirst().dropLast() {
                if current.children[part] == nil {
                    current.children[part] = MutableNode(name: part)
                }
                // Move current down one level by value, then reassign back up later
                let next = current.children[part]!
                current.children[part] = next
            }
            let lastPart = parts.last!
            if current.children[lastPart] == nil {
                current.children[lastPart] = MutableNode(name: lastPart)
            }
            var lastNode = current.children[lastPart]!
            lastNode.entries.append(e)
            current.children[lastPart] = lastNode
            roots[first] = current
        }
        // Convert to immutable SysctlNode
        func convert(_ m: MutableNode) -> SysctlNode {
            let children = m.children.values.sorted(by: { $0.name < $1.name }).map(convert)
            let sortedEntries = m.entries.sorted { $0.name < $1.name }
            return SysctlNode(name: m.name, children: children, entries: sortedEntries)
        }
        let nodes = roots.values.sorted(by: { $0.name < $1.name }).map(convert)
        return nodes
    }

    /// Returns a fresh value from the service if available, otherwise the cached value.
    func refreshValue(for entry: SysctlEntry) -> String {
        service.read(entry.name) ?? entry.value
    }

    /// Attempts to set a new value for the given entry. Updates caches and hierarchy on success.
    func setValue(for entry: SysctlEntry, to newValue: String) {
        Task { @MainActor in
            do {
                try service.set(entry.name, to: newValue, requireAdmin: administratorMode)
                // Update cache
                if let idx = allEntries.firstIndex(where: { $0.name == entry.name }) {
                    let old = allEntries[idx]
                    allEntries[idx] = SysctlEntry(name: old.name, value: newValue)
                }
                if let idx = entries.firstIndex(where: { $0.name == entry.name }) {
                    let old = entries[idx]
                    entries[idx] = SysctlEntry(name: old.name, value: newValue)
                }
                self.rebuildHierarchyForCurrentEntries()
            } catch {
                self.errorMessage = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
            }
        }
    }

    // MARK: - Export / Import

    /// Serializes the full configuration into lines of `key=value`.
    func exportConfiguration() -> String {
        // key=value per line
        let lines = allEntries.sorted { $0.name < $1.name }.map { "\($0.name)=\($0.value)" }
        return lines.joined(separator: "\n")
    }

    /// Parses `key=value` lines and applies them if the keys exist in the current cache.
    func applyConfiguration(from text: String) {
        let lines = text.split(whereSeparator: { $0.isNewline })
        for line in lines {
            guard let eq = line.firstIndex(of: "=") else { continue }
            let key = String(line[..<eq]).trimmingCharacters(in: .whitespaces)
            let value = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            if let entry = allEntries.first(where: { $0.name == key }) {
                setValue(for: entry, to: value)
            }
        }
    }

    /// Writes the serialized configuration to a file URL.
    func exportToURL(_ url: URL) throws {
        let text = exportConfiguration()
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// Reads a file URL and applies its configuration.
    func importFromURL(_ url: URL) throws {
        let text = try String(contentsOf: url, encoding: .utf8)
        applyConfiguration(from: text)
    }
}

