import Foundation
import Cocoa

/// Manages different types of keep-awake sessions
class SessionManager {
    static let shared = SessionManager()

    enum SessionType: Equatable {
        case indefinite
        case timed(TimeInterval)
        case untilTime(Date)
        case whileAppRunning(String, pid_t)  // App name, process ID
        case whileDownloading
        case whileClaudeCodeRunning

        var description: String {
            switch self {
            case .indefinite:
                return "Indefinitely"
            case .timed(let interval):
                return formatDuration(interval)
            case .untilTime(let date):
                let formatter = DateFormatter()
                formatter.timeStyle = .short
                return "Until \(formatter.string(from: date))"
            case .whileAppRunning(let name, _):
                return "While \(name) is running"
            case .whileDownloading:
                return "While downloading"
            case .whileClaudeCodeRunning:
                return "While Claude Code is running"
            }
        }

        private func formatDuration(_ interval: TimeInterval) -> String {
            let hours = Int(interval) / 3600
            let minutes = (Int(interval) % 3600) / 60

            if hours > 0 && minutes > 0 {
                return "\(hours)h \(minutes)m"
            } else if hours > 0 {
                return "\(hours) hour\(hours > 1 ? "s" : "")"
            } else {
                return "\(minutes) minute\(minutes > 1 ? "s" : "")"
            }
        }
    }

    private(set) var currentSession: SessionType?
    private(set) var sessionStartTime: Date?
    private(set) var remainingTime: TimeInterval = 0

    private var timer: Timer?
    private var appObserver: Any?

    var isSessionActive: Bool {
        return currentSession != nil
    }

    private init() {}

    // MARK: - Session Control

    /// Start an indefinite session
    func startIndefiniteSession() {
        endCurrentSession()
        currentSession = .indefinite
        sessionStartTime = Date()
        PowerManager.shared.startPreventingSleep(reason: "Amp OSS: Indefinite Session")
        notifySessionUpdate()
    }

    /// Start a timed session
    func startTimedSession(duration: TimeInterval) {
        endCurrentSession()
        currentSession = .timed(duration)
        sessionStartTime = Date()
        remainingTime = duration
        PowerManager.shared.startPreventingSleep(reason: "Amp OSS: Timed Session")
        startTimer()
        notifySessionUpdate()
    }

    /// Start a session until a specific time
    func startSessionUntil(date: Date) {
        endCurrentSession()
        let duration = date.timeIntervalSinceNow
        guard duration > 0 else { return }

        currentSession = .untilTime(date)
        sessionStartTime = Date()
        remainingTime = duration
        PowerManager.shared.startPreventingSleep(reason: "Amp OSS: Until \(date)")
        startTimer()
        notifySessionUpdate()
    }

    /// Start a session while a specific app is running
    func startSessionWhileAppRunning(appName: String, pid: pid_t) {
        endCurrentSession()
        currentSession = .whileAppRunning(appName, pid)
        sessionStartTime = Date()
        PowerManager.shared.startPreventingSleep(reason: "Amp OSS: While \(appName) Running")

        // Monitor for app termination
        startAppMonitoring(pid: pid)
        notifySessionUpdate()
    }

    /// Start a session while files are downloading
    func startDownloadingSession() {
        endCurrentSession()
        currentSession = .whileDownloading
        sessionStartTime = Date()
        PowerManager.shared.startPreventingSleep(reason: "Amp OSS: While Downloading")
        DownloadMonitor.shared.startMonitoring { [weak self] in
            self?.endCurrentSession()
        }
        notifySessionUpdate()
    }

    /// Start a session while Claude Code is running
    func startClaudeCodeSession() {
        endCurrentSession()
        currentSession = .whileClaudeCodeRunning
        sessionStartTime = Date()
        PowerManager.shared.startPreventingSleep(reason: "Amp OSS: While Claude Code Running")
        // Monitor all Claude Code processes - ends when none are running
        AutoClaudeCodeMonitor.shared.startMonitoring { [weak self] in
            self?.endCurrentSession()
        }
        notifySessionUpdate()
    }

    /// End the current session
    func endCurrentSession() {
        timer?.invalidate()
        timer = nil

        if let observer = appObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            appObserver = nil
        }

        DownloadMonitor.shared.stopMonitoring()
        ClaudeCodeMonitor.shared.stopMonitoring()
        AutoClaudeCodeMonitor.shared.stopMonitoring()

        currentSession = nil
        sessionStartTime = nil
        remainingTime = 0

        PowerManager.shared.stopPreventingSleep()
        notifySessionUpdate()
    }

    // MARK: - Timer Management

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateTimer()
        }
    }

    private func updateTimer() {
        guard let startTime = sessionStartTime else { return }

        switch currentSession {
        case .timed(let duration):
            remainingTime = duration - Date().timeIntervalSince(startTime)
        case .untilTime(let date):
            remainingTime = date.timeIntervalSinceNow
        default:
            break
        }

        if remainingTime <= 0 {
            endCurrentSession()
        } else {
            NotificationCenter.default.post(name: .sessionTimeUpdated, object: nil)
        }
    }

    // MARK: - App Monitoring

    private func startAppMonitoring(pid: pid_t) {
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  case .whileAppRunning(_, let monitoredPid) = self?.currentSession,
                  app.processIdentifier == monitoredPid else { return }

            self?.endCurrentSession()
        }
    }

    // MARK: - Helpers

    private func notifySessionUpdate() {
        NotificationCenter.default.post(name: .sessionStateChanged, object: nil)
    }

    func formattedRemainingTime() -> String? {
        guard remainingTime > 0 else { return nil }

        let hours = Int(remainingTime) / 3600
        let minutes = (Int(remainingTime) % 3600) / 60
        let seconds = Int(remainingTime) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
}
