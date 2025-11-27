/// ContentView.swift
/// Main SwiftUI view hierarchy for Blarion, including theming, navigation, and editor UI.

import SwiftUI
import Combine

/// Defines a visual theme for the app, including colors and typography.
struct AppTheme: Identifiable, Equatable {
    let id: String
    let displayName: String

    // Colors
    let background: Color
    let accent: Color
    let listRowEven: Color
    let listRowOdd: Color

    // Fonts
    let titleFont: Font
    let bodyFont: Font
    let monoFont: Font

    // Whether this is a dark appearance suggestion
    let isDark: Bool

    static let system = AppTheme(
        id: "system",
        displayName: "System",
        background: Color(.windowBackgroundColor),
        accent: .accentColor,
        listRowEven: Color(.controlBackgroundColor).opacity(0.6),
        listRowOdd: Color(.alternatingContentBackgroundColors[1]),
        titleFont: .system(.title, design: .default).weight(.semibold),
        bodyFont: .system(.body, design: .default),
        monoFont: .system(.body, design: .monospaced),
        isDark: false
    )

    // Light themes
    static let lightClassic = AppTheme(
        id: "light.classic",
        displayName: "Light Classic",
        background: Color(white: 0.98),
        accent: .blue,
        listRowEven: Color(white: 0.96),
        listRowOdd: Color(white: 0.92),
        titleFont: .system(.title2, design: .default).weight(.medium),
        bodyFont: .system(.body, design: .default),
        monoFont: .system(.callout, design: .monospaced),
        isDark: false
    )

    static let lightPaper = AppTheme(
        id: "light.paper",
        displayName: "Paper",
        background: Color(white: 0.99),
        accent: .orange,
        listRowEven: Color(white: 0.97),
        listRowOdd: Color(white: 0.94),
        titleFont: .system(.title2, design: .serif),
        bodyFont: .system(.body, design: .serif),
        monoFont: .system(.callout, design: .monospaced),
        isDark: false
    )

    static let lightIrelandGreen = AppTheme(
        id: "light.ireland",
        displayName: "Ireland Green",
        background: Color(red: 0.93, green: 0.98, blue: 0.94),
        accent: Color(red: 0.0, green: 0.5, blue: 0.22),
        listRowEven: Color(red: 0.88, green: 0.96, blue: 0.90),
        listRowOdd: Color(red: 0.82, green: 0.93, blue: 0.86),
        titleFont: .system(.title2, design: .rounded).weight(.semibold),
        bodyFont: .system(.body, design: .rounded),
        monoFont: .system(.callout, design: .monospaced),
        isDark: false
    )

    // Dark themes
    static let darkSystemy = AppTheme(
        id: "dark.systemy",
        displayName: "Dark Systemy",
        background: Color.black.opacity(0.94),
        accent: .cyan,
        listRowEven: Color.white.opacity(0.04),
        listRowOdd: Color.white.opacity(0.08),
        titleFont: .system(.title2, design: .default).weight(.semibold),
        bodyFont: .system(.body, design: .default),
        monoFont: .system(.callout, design: .monospaced),
        isDark: true
    )

    static let darkDesertMidnight = AppTheme(
        id: "dark.desertmidnight",
        displayName: "Desert Midnight",
        background: LinearGradient(colors: [
            Color(red: 0.05, green: 0.04, blue: 0.03),
            Color(red: 0.11, green: 0.08, blue: 0.05)
        ], startPoint: .topLeading, endPoint: .bottomTrailing).asColor,
        accent: Color(red: 0.95, green: 0.73, blue: 0.40),
        listRowEven: Color.white.opacity(0.05),
        listRowOdd: Color.white.opacity(0.10),
        titleFont: .system(.title2, design: .rounded).weight(.bold),
        bodyFont: .system(.body, design: .rounded),
        monoFont: .system(.callout, design: .monospaced),
        isDark: true
    )

    static let darkMidnight = AppTheme(
        id: "dark.midnight",
        displayName: "Midnight",
        background: LinearGradient(colors: [
            Color(red: 0.02, green: 0.02, blue: 0.05),
            Color(red: 0.00, green: 0.08, blue: 0.12)
        ], startPoint: .topLeading, endPoint: .bottomTrailing).asColor,
        accent: .cyan,
        listRowEven: Color.white.opacity(0.03),
        listRowOdd: Color.white.opacity(0.08),
        titleFont: .system(.title2, design: .default).weight(.semibold),
        bodyFont: .system(.body, design: .default),
        monoFont: .system(.callout, design: .monospaced),
        isDark: true
    )

    static let lightThemes: [AppTheme] = [lightClassic, lightPaper, lightIrelandGreen]
    static let darkThemes: [AppTheme] = [darkSystemy, darkDesertMidnight, darkMidnight]
    static let all: [AppTheme] = [system] + lightThemes + darkThemes
}

/// Publishes the current `AppTheme` for the UI to consume.
final class ThemeManager: ObservableObject {
    @Published var current: AppTheme = .system
}

#if os(macOS)
import AppKit

/// Converts a SwiftUI `LinearGradient` into a tiling `Color` by rendering it into an `NSImage`.
private extension LinearGradient {
    var asColor: Color {
        Color(nsColor: NSColor(patternImage: NSImage.renderGradient(self)))
    }
}

private extension NSImage {
    static func renderGradient(_ gradient: LinearGradient, size: CGSize = CGSize(width: 4, height: 4)) -> NSImage {
        let hostingView = NSHostingView(rootView: gradient)
        hostingView.frame = CGRect(origin: .zero, size: size)
        hostingView.layoutSubtreeIfNeeded()

        if let rep = hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds) {
            hostingView.cacheDisplay(in: hostingView.bounds, to: rep)
            let image = NSImage(size: size)
            image.addRepresentation(rep)
            return image
        } else {
            // Fallback: create a transparent image if caching fails
            let image = NSImage(size: size)
            image.lockFocus()
            NSColor.clear.set()
            NSBezierPath(rect: CGRect(origin: .zero, size: size)).fill()
            image.unlockFocus()
            return image
        }
    }
}
#else
import UIKit

/// Converts a SwiftUI `LinearGradient` into a tiling `Color` by rendering it into a `UIImage`.
private extension LinearGradient {
    var asColor: Color {
        Color(uiColor: UIColor(patternImage: UIImage.renderGradient(self)))
    }
}

private extension UIImage {
    static func renderGradient(_ gradient: LinearGradient, size: CGSize = CGSize(width: 4, height: 4)) -> UIImage {
        let controller = UIHostingController(rootView: gradient)
        controller.view.frame = CGRect(origin: .zero, size: size)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true)
        }
    }
}
#endif

/// The main application view consisting of a `NavigationSplitView` with sidebar, content list,
/// and detail editor, plus a loading overlay. Integrates with theming and selection.
struct ContentView: View {
    @StateObject private var viewModel = SysctlViewModel()
    @StateObject private var themeManager = ThemeManager()

    @State private var selectedNode: SysctlViewModel.SysctlNode? = nil
    @State private var selectedEntry: SysctlEntry? = nil
    @State private var draftValue: String = ""

    var body: some View {
        ZStack {
            themeManager.current.background.ignoresSafeArea()
            #if os(macOS)
            NavigationSplitView {
                sidebar
            } content: {
                contentList
                    .navigationTitle("sysctl Browser 🌙")
                    .toolbar {
                        Menu {
                            ForEach(AppTheme.all) { t in
                                Button {
                                    themeManager.current = t
                                } label: {
                                    Label(t.displayName, systemImage: themeManager.current == t ? "checkmark.circle.fill" : "circle")
                                }
                            }
                        } label: {
                            Label("Theme", systemImage: "paintpalette")
                        }
                    }
            } detail: {
                detailView
            }
            .tint(themeManager.current.accent)
            .preferredColorScheme(themeManager.current.isDark ? .dark : .light)
            #else
            Text("sysctl is not available on this platform.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding()
            #endif

            if viewModel.isLoading {
                loadingOverlay
            }
        }
        .alert(item: Binding(
            get: { viewModel.errorMessage.map { ErrorItem(message: $0) } },
            set: { _ in viewModel.errorMessage = nil }
        )) { item in
            Alert(title: Text("Error"), message: Text(item.message), dismissButton: .default(Text("OK")))
        }
        .onChange(of: selectedEntry) { _, newValue in
            if let entry = newValue {
                draftValue = viewModel.refreshValue(for: entry)
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List {
            Section {
                HStack {
                    Image(systemName: "magnifyingglass")
                    TextField("Search 🔎", text: $viewModel.searchText)
                        .textFieldStyle(.roundedBorder)
                }
            }

            #if os(macOS)
            Section("Mode") {
                Toggle(isOn: $viewModel.administratorMode) {
                    Label("Administrator Mode 🔐", systemImage: "lock.trianglebadge.exclamationmark")
                }
                .toggleStyle(.switch)
            }
            #endif

            Section("Browse") {
                if viewModel.rootNodes.isEmpty {
                    Text("No categories yet…")
                        .foregroundStyle(.secondary)
                } else {
                    // Hierarchical navigation built from dot-separated sysctl keys
                    OutlineGroup(viewModel.rootNodes, children: \.optionalChildren) { node in
                        Button {
                            selectedNode = node
                        } label: {
                            Label(node.name, systemImage: "folder")
                        }
                    }
                }
            }

            Section("Actions") {
                Button {
                    Task { await viewModel.load() }
                } label: {
                    Label("Reload 🔄", systemImage: "arrow.clockwise")
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
    }

    // MARK: - Content (Entries List)

    private var visibleEntries: [SysctlEntry] {
        if let node = selectedNode {
            return flattenedEntries(from: node).sorted { $0.name < $1.name }
        }
        return viewModel.entries
    }

    private func flattenedEntries(from node: SysctlViewModel.SysctlNode) -> [SysctlEntry] {
        var result = node.entries
        for child in node.children {
            result.append(contentsOf: flattenedEntries(from: child))
        }
        return result
    }

    private var contentList: some View {
        Group {
            if viewModel.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.large)
                    Text("Loading…")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // Middle pane list of visible entries with single selection
                List(visibleEntries, selection: $selectedEntry) { entry in
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.name)
                                .font(themeManager.current.monoFont)
                                .textSelection(.enabled)
                            Text(viewModel.refreshValue(for: entry))
                                .font(.system(.callout, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                        Spacer()
                        Button {
                            selectedEntry = entry
                            draftValue = viewModel.refreshValue(for: entry)
                        } label: {
                            Label("Edit ✏️", systemImage: "pencil")
                        }
                        .buttonStyle(.bordered)
                    }
                    .listRowBackground(((visibleEntries.firstIndex(of: entry) ?? 0).isMultiple(of: 2) ? themeManager.current.listRowEven : themeManager.current.listRowOdd))
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .overlay {
                    if visibleEntries.isEmpty && !viewModel.isLoading {
                        ContentUnavailableView("No Results", systemImage: "doc.text.magnifyingglass", description: Text("Try a different search."))
                    }
                }
            }
        }
    }

    // MARK: - Detail (Editor)

    private var detailView: some View {
        Group {
            // Editor pane for the selected entry; revert/save/reload controls
            if let entry = selectedEntry {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Edit Setting ✏️", systemImage: "slider.horizontal.3")
                        .font(.headline)
                    Text(entry.name)
                        .font(.system(.title3, design: .monospaced))
                        .textSelection(.enabled)

                    TextField("Value", text: $draftValue, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))

                    HStack {
                        Button {
                            draftValue = viewModel.refreshValue(for: entry)
                        } label: {
                            Label("Revert ↩️", systemImage: "arrow.uturn.backward")
                        }

                        Button {
                            viewModel.setValue(for: entry, to: draftValue)
                        } label: {
                            Label("Save 💾", systemImage: "square.and.arrow.down")
                        }
                        .keyboardShortcut(.defaultAction)

                        Spacer()

                        Button {
                            Task { await viewModel.load() }
                        } label: {
                            Label("Reload 🔄", systemImage: "arrow.clockwise")
                        }
                    }

                    Spacer()
                }
                .padding()
            } else {
                ContentUnavailableView("Select a setting", systemImage: "slider.horizontal.3", description: Text("Choose a sysctl key from the middle list to view and edit."))
            }
        }
        .background(themeManager.current.listRowEven.opacity(0.5))
    }

    // MARK: - Loading Overlay

    private var loadingOverlay: some View {
        // Full-screen loading overlay during expensive operations
        ZStack {
            themeManager.current.background.ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.large)
                Text("Loading sysctl variables… 🌙")
                    .font(.headline)
            }
            .padding(24)
            .background(themeManager.current.listRowOdd, in: RoundedRectangle(cornerRadius: 16))
            .shadow(radius: 20)
        }
    }
}

private extension SysctlViewModel.SysctlNode {
    var optionalChildren: [SysctlViewModel.SysctlNode]? {
        children.isEmpty ? nil : children
    }
}

private struct ErrorItem: Identifiable { let id = UUID(); let message: String }

#Preview {
    ContentView()
}

