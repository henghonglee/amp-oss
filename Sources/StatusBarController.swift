import Cocoa

/// Controls the menu bar status item and menu
class StatusBarController: NSObject {
    private var statusItem: NSStatusItem!
    private var menu: NSMenu!

    // Menu items that need updating
    private var sessionStatusItem: NSMenuItem!
    private var endSessionItem: NSMenuItem!

    override init() {
        super.init()
        setupStatusItem()
        setupMenu()
        setupObservers()
        updateMenuState()
    }

    // MARK: - Setup

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            updateIcon(active: false)
            button.action = #selector(statusItemClicked)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func statusItemClicked() {
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        // Clear the menu after showing so we can update it next time
        DispatchQueue.main.async { [weak self] in
            self?.statusItem.menu = nil
        }
    }

    private func setupMenu() {
        menu = NSMenu()
        menu.delegate = self

        // Session status (shown when active)
        sessionStatusItem = NSMenuItem(title: "Session Active", action: nil, keyEquivalent: "")
        sessionStatusItem.isHidden = true
        menu.addItem(sessionStatusItem)

        // End Session
        endSessionItem = NSMenuItem(title: "End Session", action: #selector(endSession), keyEquivalent: "e")
        endSessionItem.target = self
        endSessionItem.isHidden = true
        menu.addItem(endSessionItem)

        menu.addItem(NSMenuItem.separator())

        // Start New Session submenu
        let startItem = NSMenuItem(title: "Start New Session:", action: nil, keyEquivalent: "")
        startItem.isEnabled = false
        menu.addItem(startItem)

        // Indefinitely
        let indefiniteItem = NSMenuItem(title: "Indefinitely", action: #selector(startIndefinite), keyEquivalent: "i")
        indefiniteItem.keyEquivalentModifierMask = .command
        indefiniteItem.target = self
        indefiniteItem.indentationLevel = 1
        menu.addItem(indefiniteItem)

        // Minutes submenu
        let minutesItem = NSMenuItem(title: "Minutes", action: nil, keyEquivalent: "")
        minutesItem.indentationLevel = 1
        minutesItem.submenu = createMinutesSubmenu()
        menu.addItem(minutesItem)

        // Hours submenu
        let hoursItem = NSMenuItem(title: "Hours", action: nil, keyEquivalent: "")
        hoursItem.indentationLevel = 1
        hoursItem.submenu = createHoursSubmenu()
        menu.addItem(hoursItem)

        // Other Time/Until submenu
        let otherTimeItem = NSMenuItem(title: "Other Time/Until", action: nil, keyEquivalent: "")
        otherTimeItem.indentationLevel = 1
        otherTimeItem.submenu = createOtherTimeSubmenu()
        menu.addItem(otherTimeItem)

        // While App is Running submenu
        let whileAppItem = NSMenuItem(title: "While App is Running", action: nil, keyEquivalent: "")
        whileAppItem.indentationLevel = 1
        whileAppItem.submenu = createRunningAppsSubmenu()
        menu.addItem(whileAppItem)

        // While File is Downloading
        let downloadItem = NSMenuItem(title: "While File is Downloading...", action: #selector(startWhileDownloading), keyEquivalent: "f")
        downloadItem.keyEquivalentModifierMask = .command
        downloadItem.target = self
        downloadItem.indentationLevel = 1
        menu.addItem(downloadItem)

        // While Claude Code is Running
        let claudeCodeItem = NSMenuItem(title: "While Claude Code is Running...", action: #selector(startWhileClaudeCode), keyEquivalent: "c")
        claudeCodeItem.keyEquivalentModifierMask = .command
        claudeCodeItem.target = self
        claudeCodeItem.indentationLevel = 1
        menu.addItem(claudeCodeItem)

        menu.addItem(NSMenuItem.separator())

        // Quick Settings submenu
        let quickSettingsItem = NSMenuItem(title: "Quick Settings", action: nil, keyEquivalent: "")
        quickSettingsItem.submenu = createQuickSettingsSubmenu()
        menu.addItem(quickSettingsItem)

        // Settings
        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = .command
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        // About
        let aboutItem = NSMenuItem(title: "About Amp OSS", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        // Feedback
        let feedbackItem = NSMenuItem(title: "Feedback & Support", action: nil, keyEquivalent: "")
        feedbackItem.submenu = createFeedbackSubmenu()
        menu.addItem(feedbackItem)

        menu.addItem(NSMenuItem.separator())

        // Quit
        let quitItem = NSMenuItem(title: "Quit Amp OSS", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = .command
        quitItem.target = self
        menu.addItem(quitItem)
    }

    // MARK: - Submenus

    private func createMinutesSubmenu() -> NSMenu {
        let submenu = NSMenu()
        let minutes = [5, 10, 15, 20, 25, 30, 45]

        for min in minutes {
            let item = NSMenuItem(title: "\(min) Minutes", action: #selector(startTimedSession(_:)), keyEquivalent: "")
            item.target = self
            item.tag = min * 60  // Store seconds in tag
            submenu.addItem(item)
        }

        return submenu
    }

    private func createHoursSubmenu() -> NSMenu {
        let submenu = NSMenu()
        let hours = [1, 2, 3, 4, 5, 6, 8, 10, 12]

        for hour in hours {
            let title = hour == 1 ? "1 Hour" : "\(hour) Hours"
            let item = NSMenuItem(title: title, action: #selector(startTimedSession(_:)), keyEquivalent: "")
            item.target = self
            item.tag = hour * 3600  // Store seconds in tag
            submenu.addItem(item)
        }

        return submenu
    }

    private func createOtherTimeSubmenu() -> NSMenu {
        let submenu = NSMenu()

        let customItem = NSMenuItem(title: "Custom Duration...", action: #selector(showCustomDuration), keyEquivalent: "")
        customItem.target = self
        submenu.addItem(customItem)

        submenu.addItem(NSMenuItem.separator())

        let untilItem = NSMenuItem(title: "Until Time...", action: #selector(showUntilTime), keyEquivalent: "")
        untilItem.target = self
        submenu.addItem(untilItem)

        return submenu
    }

    private func createRunningAppsSubmenu() -> NSMenu {
        let submenu = NSMenu()
        submenu.delegate = self

        // This will be populated dynamically
        refreshRunningAppsSubmenu(submenu)

        return submenu
    }

    private func refreshRunningAppsSubmenu(_ submenu: NSMenu) {
        submenu.removeAllItems()

        let apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.localizedName != nil }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }

        for app in apps {
            guard let name = app.localizedName else { continue }

            let item = NSMenuItem(title: name, action: #selector(startWhileAppRunning(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = app
            item.image = app.icon
            item.image?.size = NSSize(width: 16, height: 16)
            submenu.addItem(item)
        }
    }

    private func createQuickSettingsSubmenu() -> NSMenu {
        let submenu = NSMenu()

        let displaySleepItem = NSMenuItem(title: "Allow Display Sleep", action: #selector(toggleDisplaySleep(_:)), keyEquivalent: "")
        displaySleepItem.target = self
        displaySleepItem.state = Settings.shared.allowDisplaySleep ? .on : .off
        submenu.addItem(displaySleepItem)

        let screenSaverItem = NSMenuItem(title: "Allow Screen Saver", action: #selector(toggleScreenSaver(_:)), keyEquivalent: "")
        screenSaverItem.target = self
        screenSaverItem.state = Settings.shared.allowScreenSaver ? .on : .off
        submenu.addItem(screenSaverItem)

        submenu.addItem(NSMenuItem.separator())

        let launchAtLoginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin(_:)), keyEquivalent: "")
        launchAtLoginItem.target = self
        launchAtLoginItem.state = Settings.shared.launchAtLogin ? .on : .off
        submenu.addItem(launchAtLoginItem)

        return submenu
    }

    private func createFeedbackSubmenu() -> NSMenu {
        let submenu = NSMenu()

        let githubItem = NSMenuItem(title: "GitHub Repository", action: #selector(openGitHub), keyEquivalent: "")
        githubItem.target = self
        submenu.addItem(githubItem)

        let issuesItem = NSMenuItem(title: "Report an Issue", action: #selector(reportIssue), keyEquivalent: "")
        issuesItem.target = self
        submenu.addItem(issuesItem)

        return submenu
    }

    // MARK: - Actions

    @objc private func startIndefinite() {
        SessionManager.shared.startIndefiniteSession()
    }

    @objc private func startTimedSession(_ sender: NSMenuItem) {
        let seconds = TimeInterval(sender.tag)
        SessionManager.shared.startTimedSession(duration: seconds)
    }

    @objc private func startWhileAppRunning(_ sender: NSMenuItem) {
        guard let app = sender.representedObject as? NSRunningApplication,
              let name = app.localizedName else { return }

        SessionManager.shared.startSessionWhileAppRunning(appName: name, pid: app.processIdentifier)
    }

    @objc private func startWhileDownloading() {
        SessionManager.shared.startDownloadingSession()
    }

    @objc private func startWhileClaudeCode() {
        SessionManager.shared.startClaudeCodeSession()
    }

    @objc private func endSession() {
        SessionManager.shared.endCurrentSession()
    }

    @objc private func showCustomDuration() {
        let alert = NSAlert()
        alert.messageText = "Custom Duration"
        alert.informativeText = "Enter duration in minutes:"
        alert.addButton(withTitle: "Start")
        alert.addButton(withTitle: "Cancel")

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 100, height: 24))
        input.placeholderString = "30"
        alert.accessoryView = input

        if alert.runModal() == .alertFirstButtonReturn {
            if let minutes = Int(input.stringValue), minutes > 0 {
                SessionManager.shared.startTimedSession(duration: TimeInterval(minutes * 60))
            }
        }
    }

    @objc private func showUntilTime() {
        let alert = NSAlert()
        alert.messageText = "Keep Awake Until"
        alert.informativeText = "Select time:"
        alert.addButton(withTitle: "Start")
        alert.addButton(withTitle: "Cancel")

        let picker = NSDatePicker(frame: NSRect(x: 0, y: 0, width: 200, height: 30))
        picker.datePickerMode = .single
        picker.datePickerElements = .hourMinute
        picker.minDate = Date()
        picker.dateValue = Date().addingTimeInterval(3600)
        alert.accessoryView = picker

        if alert.runModal() == .alertFirstButtonReturn {
            SessionManager.shared.startSessionUntil(date: picker.dateValue)
        }
    }

    @objc private func toggleDisplaySleep(_ sender: NSMenuItem) {
        Settings.shared.allowDisplaySleep.toggle()
        sender.state = Settings.shared.allowDisplaySleep ? .on : .off
    }

    @objc private func toggleScreenSaver(_ sender: NSMenuItem) {
        Settings.shared.allowScreenSaver.toggle()
        sender.state = Settings.shared.allowScreenSaver ? .on : .off
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        Settings.shared.launchAtLogin.toggle()
        sender.state = Settings.shared.launchAtLogin ? .on : .off
    }

    @objc private func openSettings() {
        SettingsWindowController.shared.showWindow(nil)
    }

    @objc private func showAbout() {
        let alert = NSAlert()
        alert.messageText = "Amp OSS"
        alert.informativeText = "Version 1.0.0\n\nAn open-source app to keep your Mac awake.\n\nLicensed under MIT License."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    @objc private func openGitHub() {
        if let url = URL(string: "https://github.com/user/amphetamine-oss") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func reportIssue() {
        if let url = URL(string: "https://github.com/user/amphetamine-oss/issues") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        SessionManager.shared.endCurrentSession()
        NSApplication.shared.terminate(nil)
    }

    // MARK: - State Updates

    private func setupObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sessionStateChanged),
            name: .sessionStateChanged,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sessionTimeUpdated),
            name: .sessionTimeUpdated,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(claudeStatsUpdated(_:)),
            name: .claudeStatsUpdated,
            object: nil
        )
    }

    @objc private func sessionStateChanged() {
        updateMenuState()
    }

    @objc private func sessionTimeUpdated() {
        updateSessionStatusItem()
    }

    @objc private func claudeStatsUpdated(_ notification: Notification) {
        guard let stats = notification.userInfo?["stats"] as? ClaudeStats else { return }
        updateStatsDisplay(stats: stats)
    }

    private func updateMenuState() {
        let isActive = SessionManager.shared.isSessionActive
        updateIcon(active: isActive)

        sessionStatusItem.isHidden = !isActive
        endSessionItem.isHidden = !isActive

        // Clear stats when not in Claude Code mode
        if case .whileClaudeCodeRunning = SessionManager.shared.currentSession {
            // Stats will be updated by notification
        } else {
            clearStatsDisplay()
        }

        updateSessionStatusItem()
    }

    private func updateSessionStatusItem() {
        guard let session = SessionManager.shared.currentSession else {
            sessionStatusItem.title = ""
            return
        }

        var title = session.description
        if let remaining = SessionManager.shared.formattedRemainingTime() {
            title += " (\(remaining))"
        }
        sessionStatusItem.title = title
    }

    private func updateIcon(active: Bool) {
        guard let button = statusItem.button else { return }

        // Use SF Symbols for the icon
        let imageName = active ? "bolt.fill" : "bolt"
        if let image = NSImage(systemSymbolName: imageName, accessibilityDescription: "Amp OSS") {
            let config = NSImage.SymbolConfiguration(pointSize: 16, weight: .regular)
            button.image = image.withSymbolConfiguration(config)
        }
    }

    private func updateStatsDisplay(stats: ClaudeStats) {
        guard let button = statusItem.button else { return }

        // Only show stats when in Claude Code mode
        guard case .whileClaudeCodeRunning = SessionManager.shared.currentSession else {
            clearStatsDisplay()
            return
        }

        var statsText: String
        if stats.isRunning {
            // Claude Code is running - show normal stats
            let cpuStr = String(format: "%.0f%%", stats.cpuPercent)
            let ingressStr = formatBytes(stats.ingressBytesPerSec)
            let egressStr = formatBytes(stats.egressBytesPerSec)
            statsText = " \(cpuStr) ↓\(ingressStr) ↑\(egressStr)"
        } else {
            // Claude Code stopped - show countdown
            let remaining = Int(stats.cpuPercent)
            statsText = " idle \(remaining)s"
        }

        // Set title and ensure image stays visible
        button.title = statsText
        button.imagePosition = .imageLeading

        // Re-apply the image to ensure it doesn't disappear
        let imageName = "bolt.fill"
        if let image = NSImage(systemSymbolName: imageName, accessibilityDescription: "Amp OSS") {
            let config = NSImage.SymbolConfiguration(pointSize: 16, weight: .regular)
            button.image = image.withSymbolConfiguration(config)
        }
    }

    private func clearStatsDisplay() {
        guard let button = statusItem.button else { return }
        button.title = ""
    }

    private func formatBytes(_ bytes: UInt64) -> String {
        if bytes >= 1_000_000 {
            return String(format: "%.1fMB/s", Double(bytes) / 1_000_000.0)
        } else if bytes >= 1_000 {
            return String(format: "%.0fKB/s", Double(bytes) / 1_000.0)
        } else {
            return "\(bytes)B/s"
        }
    }
}


// MARK: - NSMenuDelegate
extension StatusBarController: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        // Refresh running apps submenu when opened
        for item in menu.items {
            if item.title == "While App is Running", let submenu = item.submenu {
                refreshRunningAppsSubmenu(submenu)
            }
        }
    }
}
