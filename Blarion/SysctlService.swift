/// SysctlService.swift
/// Implements listing, reading, and writing of sysctl values via `/usr/sbin/sysctl`.

import Foundation

/// Abstraction for sysctl operations to enable testing/mocking and platform separation.
protocol SysctlServicing {
    /// Returns all sysctl entries currently available on the system.
    func listAll() -> [SysctlEntry]
    /// Reads the current value for a given sysctl key.
    func read(_ name: String) -> String?
    /// Attempts to set a sysctl key to the provided value. May throw on failure or permission errors.
    func set(_ name: String, to value: String, requireAdmin: Bool) throws
}

enum SysctlError: Error, LocalizedError {
    case commandFailed(String)
    case notSupported

    var errorDescription: String? {
        switch self {
        case .commandFailed(let msg): return msg
        case .notSupported: return "Operation not supported on this platform"
        }
    }
}

/// Default implementation that shells out to `/usr/sbin/sysctl` on macOS.
final class SysctlService: SysctlServicing {
    static let shared = SysctlService()

    #if os(macOS)
    /// Invokes `sysctl -a` and parses each output line into a `SysctlEntry`.
    func listAll() -> [SysctlEntry] {
        // Use /usr/sbin/sysctl -a to list variables
        let output = runProcess(launchPath: "/usr/sbin/sysctl", arguments: ["-a"]) ?? ""
        var entries: [SysctlEntry] = []
        entries.reserveCapacity(2000)
        output.split(separator: "\n").forEach { line in
            // Format is: name: value  OR name = value depending on version
            if let sepRange = line.range(of: ": ") ?? line.range(of: " = ") {
                let name = String(line[..<sepRange.lowerBound])
                let value = String(line[sepRange.upperBound...])
                entries.append(SysctlEntry(name: name, value: value))
            }
        }
        return entries.sorted { $0.name < $1.name }
    }

    /// Invokes `sysctl <name>` and extracts the value from the output line.
    func read(_ name: String) -> String? {
        let out = runProcess(launchPath: "/usr/sbin/sysctl", arguments: [name])
        guard let out else { return nil }
        if let sepRange = out.range(of: ": ") ?? out.range(of: " = ") {
            return String(out[sepRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Attempts to set the sysctl value. Uses unprivileged mode first unless `requireAdmin` is true,
    /// and falls back to `AdminHelper` to prompt for elevation.
    func set(_ name: String, to value: String, requireAdmin: Bool) throws {
        // We'll attempt unprivileged first unless requireAdmin is true.
        if !requireAdmin {
            if let result = runProcess(launchPath: "/usr/sbin/sysctl", arguments: ["-w", "\(name)=\(value)"]) {
                // sysctl returns the variable line on success; check for permission errors
                if result.lowercased().contains("permission denied") || result.lowercased().contains("operation not permitted") {
                    throw SysctlError.commandFailed("Permission denied. Try enabling Administrator Mode.")
                }
                return
            }
            throw SysctlError.commandFailed("Failed to set sysctl value.")
        } else {
            // Use AdminHelper to run with privileges
            let command = "/usr/sbin/sysctl -w \(name)=\(shellEscape(value))"
            let result = AdminHelper.shared.runAsAdmin(command: command)
            switch result {
            case .success:
                return
            case .failure(let error):
                throw error
            }
        }
    }

    /// Executes a process and returns its combined stdout/stderr output as a string.
    ///
    /// Uses readability handlers and dispatch queues to avoid deadlocks on full pipe buffers and
    /// drains output until EOF. Returns `nil` on launch failure.
    private func runProcess(launchPath: String, arguments: [String]) -> String? {
        let process = Process()
        process.launchPath = launchPath
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        // Accumulate data asynchronously to avoid pipe buffer deadlocks
        let readHandle = pipe.fileHandleForReading
        var outputData = Data()
        let outputQueue = DispatchQueue(label: "SysctlService.runProcess.output")
        let group = DispatchGroup()
        group.enter()

        // Observe data availability and append as it comes in
        readHandle.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                // EOF
                readHandle.readabilityHandler = nil
                group.leave()
                return
            }
            outputQueue.async { outputData.append(data) }
        }

        let terminationSemaphore = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in
            // Close the write end to signal EOF and finish readability
            pipe.fileHandleForWriting.closeFile()
            terminationSemaphore.signal()
        }

        do {
            try process.run()
        } catch {
            // Clean up handler
            readHandle.readabilityHandler = nil
            return nil
        }

        // Wait for process termination (with a timeout safeguard) and output drain
        let timeoutSeconds: TimeInterval = 10
        let deadline = DispatchTime.now() + timeoutSeconds
        _ = terminationSemaphore.wait(timeout: deadline)

        // Ensure we've drained any remaining output
        group.wait()

        // Final read in case readabilityHandler missed anything after termination
        if let remaining = try? readHandle.readToEnd() {
            outputQueue.sync { outputData.append(remaining) }
        }
        // Close read handle
        readHandle.readabilityHandler = nil
        try? readHandle.close()

        guard !outputData.isEmpty else { return "" }
        return String(data: outputData, encoding: .utf8)
    }

    /// Minimal shell escaping for single-quoted values.
    private func shellEscape(_ input: String) -> String {
        // Simple shell escape for value portion
        if input.isEmpty { return "''" }
        if input.rangeOfCharacter(from: CharacterSet(charactersIn: "\' ")) != nil {
            return "'" + input.replacingOccurrences(of: "'", with: "'\\''") + "'"
        }
        return input
    }
    #else
    func listAll() -> [SysctlEntry] { return [] }
    func read(_ name: String) -> String? { return nil }
    func set(_ name: String, to value: String, requireAdmin: Bool) throws { throw SysctlError.notSupported }
    #endif
}

