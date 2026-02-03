import Foundation
import Darwin

/// Simple Claude Code process monitor (stub - main logic in AutoClaudeCodeMonitor)
class ClaudeCodeMonitor {
    static let shared = ClaudeCodeMonitor()

    private init() {}

    /// Stop monitoring (no-op, kept for compatibility)
    func stopMonitoring() {
        // No-op - main monitoring is in AutoClaudeCodeMonitor
    }

    /// Check if Claude Code is currently running
    func isClaudeCodeRunning() -> Bool {
        return !findAllClaudeProcessPIDs().isEmpty
    }

    /// Find all Claude Code process IDs
    func findAllClaudeProcessPIDs() -> [pid_t] {
        var result = [pid_t]()
        var pids = [pid_t](repeating: 0, count: 4096)
        let bufferSize = pids.count * MemoryLayout<pid_t>.size

        let bytesReturned = proc_listpids(UInt32(PROC_ALL_PIDS), 0, &pids, Int32(bufferSize))
        guard bytesReturned > 0 else { return result }

        let pidCount = Int(bytesReturned) / MemoryLayout<pid_t>.size

        for i in 0..<pidCount {
            let pid = pids[i]
            guard pid > 0 else { continue }

            var pathBuffer = [CChar](repeating: 0, count: 4096)
            let pathLength = proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
            guard pathLength > 0 else { continue }

            let path = String(cString: pathBuffer)
            let processName = (path as NSString).lastPathComponent.lowercased()

            // Check for claude specifically
            if processName == "claude" || processName.hasPrefix("claude-") {
                result.append(pid)
                continue
            }

            // For node processes, check if it's running claude
            if processName == "node" {
                if isNodeRunningClaude(pid: pid) {
                    result.append(pid)
                }
            }
        }

        return result
    }

    /// Check if a node process is running Claude Code
    private func isNodeRunningClaude(pid: pid_t) -> Bool {
        var argmax: size_t = 0
        var mib: [Int32] = [CTL_KERN, KERN_ARGMAX]
        var size = MemoryLayout<size_t>.size

        guard sysctl(&mib, 2, &argmax, &size, nil, 0) == 0 else { return false }

        var procargs = [CChar](repeating: 0, count: argmax)
        mib = [CTL_KERN, KERN_PROCARGS2, pid]
        size = argmax

        guard sysctl(&mib, 3, &procargs, &size, nil, 0) == 0 else { return false }

        let argsString = String(cString: procargs).lowercased()
        return argsString.contains("claude") || argsString.contains("@anthropic")
    }
}
