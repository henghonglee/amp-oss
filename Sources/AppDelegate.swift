import Cocoa

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarController: StatusBarController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon - this is a menu bar only app
        NSApp.setActivationPolicy(.accessory)

        // Register for termination signals to ensure cleanup
        setupSignalHandlers()

        // Initialize the status bar controller
        statusBarController = StatusBarController()

        // Start session on launch if configured
        if Settings.shared.startSessionOnLaunch {
            startDefaultSession()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        cleanup()
    }

    private func setupSignalHandlers() {
        // Handle SIGTERM (kill command)
        signal(SIGTERM) { _ in
            AppDelegate.performCleanup()
            exit(0)
        }

        // Handle SIGINT (Ctrl+C)
        signal(SIGINT) { _ in
            AppDelegate.performCleanup()
            exit(0)
        }
    }

    private static func performCleanup() {
        // Stop Claude Code monitoring
        AutoClaudeCodeMonitor.shared.stopMonitoring()
        ClaudeCodeMonitor.shared.stopMonitoring()

        // End any active session and release power assertion
        SessionManager.shared.endCurrentSession()

        // Ensure power assertion is released
        PowerManager.shared.stopPreventingSleep()
    }

    private func cleanup() {
        AppDelegate.performCleanup()
    }

    private func startDefaultSession() {
        if Settings.shared.defaultSessionType == "indefinite" {
            SessionManager.shared.startIndefiniteSession()
        } else {
            SessionManager.shared.startTimedSession(duration: Settings.shared.defaultSessionDuration)
        }
    }
}
