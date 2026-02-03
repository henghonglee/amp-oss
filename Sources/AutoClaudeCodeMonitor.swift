import Foundation
import Darwin

/// Stats structure for Claude Code activity
struct ClaudeStats {
    var isRunning: Bool = false
    var cpuPercent: Double = 0
    var ingressBytesPerSec: UInt64 = 0
    var egressBytesPerSec: UInt64 = 0
}

extension Notification.Name {
    static let claudeStatsUpdated = Notification.Name("claudeStatsUpdated")
}

/// Monitor that tracks Claude Code processes and their resource usage
class AutoClaudeCodeMonitor {
    static let shared = AutoClaudeCodeMonitor()

    private let monitorQueue = DispatchQueue(label: "com.amphetamine.autoclaudemonitor", qos: .utility)
    private var timerSource: DispatchSourceTimer?
    private var onStopped: (() -> Void)?

    // Track stats for delta calculation
    private var lastIngressBytes: UInt64 = 0
    private var lastEgressBytes: UInt64 = 0
    private var lastCPUTimes: [pid_t: UInt64] = [:]
    private var lastSampleTime: Date = Date()

    // Idle timeout tracking
    private var idleStartTime: Date?
    private let idleTimeoutSeconds: TimeInterval = 30

    private init() {}

    /// Start monitoring - calls onStopped when Claude Code exits (after 30s idle)
    func startMonitoring(onStopped: @escaping () -> Void) {
        monitorQueue.async { [weak self] in
            self?.onStopped = onStopped
            self?.lastIngressBytes = 0
            self?.lastEgressBytes = 0
            self?.lastCPUTimes = [:]
            self?.lastSampleTime = Date()
            self?.idleStartTime = nil

            // Broadcast initial stats
            self?.broadcastStats(ClaudeStats(isRunning: true))

            self?.setupTimer()
        }
    }

    /// Stop monitoring
    func stopMonitoring() {
        monitorQueue.async { [weak self] in
            self?.timerSource?.cancel()
            self?.timerSource = nil
            self?.onStopped = nil
            self?.lastCPUTimes = [:]
            self?.idleStartTime = nil

            // Clear display
            DispatchQueue.main.async {
                NotificationCenter.default.post(
                    name: .claudeStatsUpdated,
                    object: nil,
                    userInfo: ["stats": ClaudeStats()]
                )
            }
        }
    }

    private func setupTimer() {
        timerSource?.cancel()

        let timer = DispatchSource.makeTimerSource(queue: monitorQueue)
        timer.schedule(deadline: .now() + 1, repeating: .seconds(2), leeway: .milliseconds(500))

        timer.setEventHandler { [weak self] in
            self?.checkProcesses()
        }

        timerSource = timer
        timer.resume()
    }

    private func checkProcesses() {
        let pids = findAllClaudeProcessPIDs()

        if pids.isEmpty {
            // No Claude Code running - start or check idle timeout
            if idleStartTime == nil {
                idleStartTime = Date()
            }

            let idleDuration = Date().timeIntervalSince(idleStartTime!)
            if idleDuration >= idleTimeoutSeconds {
                // 30 seconds of no Claude Code - trigger callback
                broadcastStats(ClaudeStats(isRunning: false))

                guard let callback = onStopped else { return }
                onStopped = nil
                timerSource?.cancel()
                timerSource = nil
                idleStartTime = nil

                DispatchQueue.main.async {
                    callback()
                }
            } else {
                // Still waiting for timeout - show idle status
                let remaining = Int(idleTimeoutSeconds - idleDuration)
                var stats = ClaudeStats(isRunning: false)
                // Use cpuPercent to pass remaining seconds (hacky but works)
                stats.cpuPercent = Double(remaining)
                broadcastStats(stats)
            }
            return
        }

        // Claude Code is running - reset idle timer
        idleStartTime = nil

        // Aggregate stats from all processes
        var totalIngress: UInt64 = 0
        var totalEgress: UInt64 = 0
        var totalCPUPercent: Double = 0

        for pid in pids {
            let (ingress, egress) = getProcessIOBytes(pid: pid)
            totalIngress += ingress
            totalEgress += egress
            totalCPUPercent += getProcessCPUPercent(pid: pid)
        }

        // Calculate bytes per second
        let now = Date()
        let elapsed = now.timeIntervalSince(lastSampleTime)

        var ingressPerSec: UInt64 = 0
        var egressPerSec: UInt64 = 0

        if elapsed > 0 && lastIngressBytes > 0 {
            let ingressDelta = totalIngress > lastIngressBytes ? totalIngress - lastIngressBytes : 0
            let egressDelta = totalEgress > lastEgressBytes ? totalEgress - lastEgressBytes : 0
            ingressPerSec = UInt64(Double(ingressDelta) / elapsed)
            egressPerSec = UInt64(Double(egressDelta) / elapsed)
        }

        lastIngressBytes = totalIngress
        lastEgressBytes = totalEgress
        lastSampleTime = now

        let stats = ClaudeStats(
            isRunning: true,
            cpuPercent: min(totalCPUPercent, 100.0),
            ingressBytesPerSec: ingressPerSec,
            egressBytesPerSec: egressPerSec
        )

        broadcastStats(stats)
    }

    private func broadcastStats(_ stats: ClaudeStats) {
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .claudeStatsUpdated,
                object: nil,
                userInfo: ["stats": stats]
            )
        }
    }

    // MARK: - Process Detection

    private func findAllClaudeProcessPIDs() -> [pid_t] {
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

            if processName == "claude" || processName.hasPrefix("claude-") {
                result.append(pid)
                continue
            }

            if processName == "node" && isNodeRunningClaude(pid: pid) {
                result.append(pid)
            }
        }

        return result
    }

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

    // MARK: - Resource Usage

    private func getProcessIOBytes(pid: pid_t) -> (ingress: UInt64, egress: UInt64) {
        var rusage = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &rusage) { ptr in
            ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rusagePtr in
                proc_pid_rusage(pid, RUSAGE_INFO_V4, rusagePtr)
            }
        }

        guard result == 0 else { return (0, 0) }

        return (rusage.ri_diskio_bytesread, rusage.ri_diskio_byteswritten)
    }

    private func getProcessCPUPercent(pid: pid_t) -> Double {
        var taskInfo = proc_taskinfo()
        let size = Int32(MemoryLayout<proc_taskinfo>.size)

        let result = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, size)
        guard result == size else { return 0 }

        let totalCPUTime = taskInfo.pti_total_user + taskInfo.pti_total_system
        let now = Date()
        let elapsed = now.timeIntervalSince(lastSampleTime)

        if elapsed > 0, let lastCPUTime = lastCPUTimes[pid], lastCPUTime > 0 {
            let cpuTimeDelta = totalCPUTime > lastCPUTime ? totalCPUTime - lastCPUTime : 0
            let cpuPercent = (Double(cpuTimeDelta) / 1_000_000_000.0) / elapsed * 100.0
            lastCPUTimes[pid] = totalCPUTime
            return min(cpuPercent, 100.0)
        }

        lastCPUTimes[pid] = totalCPUTime
        return 0
    }

    var isMonitoring: Bool {
        return timerSource != nil
    }
}
