/// AdminHelper.swift
/// Provides a simple mechanism to run shell commands with administrator privileges on macOS
/// using AppleScript via `osascript`. For production usage, consider SMJobBless.
///
import Foundation

#if os(macOS)
/// Singleton helper to execute commands with admin privileges.
final class AdminHelper {
    static let shared = AdminHelper()

    enum AdminError: Error, LocalizedError {
        case authorizationCancelled
        case commandFailed(String)

        var errorDescription: String? {
            switch self {
            case .authorizationCancelled:
                return "Authorization cancelled by user."
            case .commandFailed(let msg):
                return msg
            }
        }
    }

    /// Executes a shell command with administrator privileges using AppleScript.
    /// - Parameter command: The command line string to execute.
    /// - Returns: `.success` on exit status 0; `.failure` with an error otherwise.
    func runAsAdmin(command: String) -> Result<Void, Error> {
        // Use AppleScript via osascript to prompt for admin password
        // Note: For production apps, consider SMJobBless and a privileged helper tool.
        let appleScript = "do shell script \"\(command.replacingOccurrences(of: "\"", with: "\\\""))\" with administrator privileges"

        let process = Process()
        process.launchPath = "/usr/bin/osascript"
        process.arguments = ["-e", appleScript]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do { try process.run() } catch {
            return .failure(error)
        }
        process.waitUntilExit()
        let status = process.terminationStatus
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        if status == 0 {
            return .success(())
        } else {
            if output.lowercased().contains("user canceled") {
                return .failure(AdminError.authorizationCancelled)
            }
            return .failure(AdminError.commandFailed(output.isEmpty ? "Unknown error" : output))
        }
    }
}
#else
/// Singleton helper to execute commands with admin privileges.
final class AdminHelper {
    static let shared = AdminHelper()
    func runAsAdmin(command: String) -> Result<Void, Error> { return .failure(SysctlError.notSupported) }
}
#endif

