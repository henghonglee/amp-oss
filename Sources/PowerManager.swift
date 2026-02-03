import Foundation
import IOKit.pwr_mgt

/// Manages power assertions to prevent macOS from sleeping
class PowerManager {
    static let shared = PowerManager()

    private var assertionID: IOPMAssertionID = 0
    private var isActive = false

    /// The type of assertion - prevents display and system sleep
    enum AssertionType {
        case preventDisplaySleep    // Keeps display on
        case preventSystemSleep     // Allows display to sleep, prevents system sleep

        var cfString: CFString {
            switch self {
            case .preventDisplaySleep:
                return kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString
            case .preventSystemSleep:
                return kIOPMAssertionTypePreventUserIdleSystemSleep as CFString
            }
        }
    }

    private init() {}

    /// Start preventing sleep
    /// - Parameters:
    ///   - reason: The reason for preventing sleep (shown in Activity Monitor)
    ///   - type: Whether to prevent display sleep or just system sleep
    /// - Returns: True if successfully started
    @discardableResult
    func startPreventingSleep(reason: String = "Amp OSS Session Active", type: AssertionType = .preventDisplaySleep) -> Bool {
        guard !isActive else { return true }

        let result = IOPMAssertionCreateWithName(
            type.cfString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &assertionID
        )

        if result == kIOReturnSuccess {
            isActive = true
            NotificationCenter.default.post(name: .sessionStateChanged, object: nil, userInfo: ["active": true])
            return true
        }

        return false
    }

    /// Stop preventing sleep
    @discardableResult
    func stopPreventingSleep() -> Bool {
        guard isActive else { return true }

        let result = IOPMAssertionRelease(assertionID)

        if result == kIOReturnSuccess {
            isActive = false
            assertionID = 0
            NotificationCenter.default.post(name: .sessionStateChanged, object: nil, userInfo: ["active": false])
            return true
        }

        return false
    }

    /// Check if currently preventing sleep
    var isPreventing: Bool {
        return isActive
    }
}

// MARK: - Notification Names
extension Notification.Name {
    static let sessionStateChanged = Notification.Name("sessionStateChanged")
    static let sessionTimeUpdated = Notification.Name("sessionTimeUpdated")
}
