import Darwin
import Foundation

enum ProcessTerminationService {
    enum SignalError: Error {
        case killFailed(errno: Int32)
    }

    static func signal(pid: pid_t, force: Bool) throws {
        let code = force ? kill(pid, SIGKILL) : kill(pid, SIGTERM)
        guard code == 0 else {
            throw SignalError.killFailed(errno: errno)
        }
    }
}

enum ProcessKillGuard {
    static func isBlocked(pid: pid_t, name: String, path: String) -> Bool {
        if pid <= 1 { return true }
        if pid == getpid() { return true }

        let lower = name.lowercased()
        if lower == "kernel_task" || lower == "launchd" { return true }
        if path == "/sbin/launchd" || path.hasSuffix("/launchd") && lower == "launchd" {
            return true
        }
        return false
    }
}
