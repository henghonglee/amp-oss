import Cocoa

/// Settings window controller
class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()

    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 450, height: 400),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Amp OSS Settings"
        window.center()

        super.init(window: window)

        setupContent()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupContent() {
        guard let window = window else { return }

        let contentView = NSView(frame: window.contentView!.bounds)
        contentView.autoresizingMask = [.width, .height]

        var yOffset: CGFloat = contentView.bounds.height - 40

        // Title
        let titleLabel = createLabel("General Settings", bold: true)
        titleLabel.frame = NSRect(x: 20, y: yOffset, width: 200, height: 20)
        contentView.addSubview(titleLabel)
        yOffset -= 35

        // Launch at Login
        let launchCheckbox = createCheckbox(
            "Launch Amp OSS at login",
            checked: Settings.shared.launchAtLogin,
            action: #selector(toggleLaunchAtLogin(_:))
        )
        launchCheckbox.frame = NSRect(x: 20, y: yOffset, width: 300, height: 20)
        contentView.addSubview(launchCheckbox)
        yOffset -= 30

        // Start session on launch
        let startOnLaunchCheckbox = createCheckbox(
            "Start session when Amp OSS launches",
            checked: Settings.shared.startSessionOnLaunch,
            action: #selector(toggleStartOnLaunch(_:))
        )
        startOnLaunchCheckbox.frame = NSRect(x: 20, y: yOffset, width: 300, height: 20)
        contentView.addSubview(startOnLaunchCheckbox)
        yOffset -= 30

        // Show time in menu bar
        let showTimeCheckbox = createCheckbox(
            "Show remaining time in menu bar",
            checked: Settings.shared.showTimeInMenuBar,
            action: #selector(toggleShowTime(_:))
        )
        showTimeCheckbox.frame = NSRect(x: 20, y: yOffset, width: 300, height: 20)
        contentView.addSubview(showTimeCheckbox)
        yOffset -= 45

        // Session Settings Title
        let sessionTitle = createLabel("Session Settings", bold: true)
        sessionTitle.frame = NSRect(x: 20, y: yOffset, width: 200, height: 20)
        contentView.addSubview(sessionTitle)
        yOffset -= 35

        // Allow display sleep
        let displaySleepCheckbox = createCheckbox(
            "Allow display to sleep during sessions",
            checked: Settings.shared.allowDisplaySleep,
            action: #selector(toggleDisplaySleep(_:))
        )
        displaySleepCheckbox.frame = NSRect(x: 20, y: yOffset, width: 300, height: 20)
        contentView.addSubview(displaySleepCheckbox)
        yOffset -= 30

        // Allow screen saver
        let screenSaverCheckbox = createCheckbox(
            "Allow screen saver during sessions",
            checked: Settings.shared.allowScreenSaver,
            action: #selector(toggleScreenSaver(_:))
        )
        screenSaverCheckbox.frame = NSRect(x: 20, y: yOffset, width: 300, height: 20)
        contentView.addSubview(screenSaverCheckbox)
        yOffset -= 45

        // Default Session Title
        let defaultTitle = createLabel("Default Session", bold: true)
        defaultTitle.frame = NSRect(x: 20, y: yOffset, width: 200, height: 20)
        contentView.addSubview(defaultTitle)
        yOffset -= 35

        // Default session type
        let typeLabel = createLabel("Default session type:")
        typeLabel.frame = NSRect(x: 20, y: yOffset, width: 150, height: 20)
        contentView.addSubview(typeLabel)

        let typePopup = NSPopUpButton(frame: NSRect(x: 170, y: yOffset - 2, width: 150, height: 25))
        typePopup.addItems(withTitles: ["Indefinite", "Timed"])
        typePopup.selectItem(withTitle: Settings.shared.defaultSessionType == "indefinite" ? "Indefinite" : "Timed")
        typePopup.target = self
        typePopup.action = #selector(sessionTypeChanged(_:))
        contentView.addSubview(typePopup)
        yOffset -= 35

        // Default duration
        let durationLabel = createLabel("Default duration:")
        durationLabel.frame = NSRect(x: 20, y: yOffset, width: 150, height: 20)
        contentView.addSubview(durationLabel)

        let durationPopup = NSPopUpButton(frame: NSRect(x: 170, y: yOffset - 2, width: 150, height: 25))
        let durations = ["30 minutes", "1 hour", "2 hours", "4 hours", "8 hours"]
        durationPopup.addItems(withTitles: durations)
        durationPopup.target = self
        durationPopup.action = #selector(durationChanged(_:))
        contentView.addSubview(durationPopup)

        window.contentView = contentView
    }

    // MARK: - Helper Methods

    private func createLabel(_ text: String, bold: Bool = false) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        if bold {
            label.font = NSFont.boldSystemFont(ofSize: 13)
        }
        return label
    }

    private func createCheckbox(_ title: String, checked: Bool, action: Selector) -> NSButton {
        let checkbox = NSButton(checkboxWithTitle: title, target: self, action: action)
        checkbox.state = checked ? .on : .off
        return checkbox
    }

    // MARK: - Actions

    @objc private func toggleLaunchAtLogin(_ sender: NSButton) {
        Settings.shared.launchAtLogin = sender.state == .on
    }

    @objc private func toggleStartOnLaunch(_ sender: NSButton) {
        Settings.shared.startSessionOnLaunch = sender.state == .on
    }

    @objc private func toggleShowTime(_ sender: NSButton) {
        Settings.shared.showTimeInMenuBar = sender.state == .on
    }

    @objc private func toggleDisplaySleep(_ sender: NSButton) {
        Settings.shared.allowDisplaySleep = sender.state == .on
    }

    @objc private func toggleScreenSaver(_ sender: NSButton) {
        Settings.shared.allowScreenSaver = sender.state == .on
    }

    @objc private func sessionTypeChanged(_ sender: NSPopUpButton) {
        Settings.shared.defaultSessionType = sender.titleOfSelectedItem == "Indefinite" ? "indefinite" : "timed"
    }

    @objc private func durationChanged(_ sender: NSPopUpButton) {
        let durations: [TimeInterval] = [1800, 3600, 7200, 14400, 28800]
        if let index = sender.indexOfSelectedItem as Int?, index >= 0 && index < durations.count {
            Settings.shared.defaultSessionDuration = durations[index]
        }
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
