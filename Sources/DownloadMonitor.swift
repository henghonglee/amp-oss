import Foundation
import Cocoa

/// Monitors for active downloads in common download locations
class DownloadMonitor {
    static let shared = DownloadMonitor()

    private var timer: Timer?
    private var onDownloadsComplete: (() -> Void)?
    private var downloadPaths: [URL] = []
    private var lastCheckHadDownloads = false

    // Common partial download extensions
    private let partialExtensions = [
        "download",     // Safari
        "crdownload",   // Chrome
        "part",         // Firefox, wget
        "partial",      // Various
        "tmp",          // Various temp files
        "temp"
    ]

    private init() {
        // Default download locations
        if let downloadsURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first {
            downloadPaths.append(downloadsURL)
        }

        // Desktop is also common
        if let desktopURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first {
            downloadPaths.append(desktopURL)
        }
    }

    /// Add additional paths to monitor
    func addDownloadPath(_ url: URL) {
        if !downloadPaths.contains(url) {
            downloadPaths.append(url)
        }
    }

    /// Start monitoring for downloads
    func startMonitoring(onComplete: @escaping () -> Void) {
        self.onDownloadsComplete = onComplete
        lastCheckHadDownloads = hasActiveDownloads()

        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            self?.checkDownloads()
        }
    }

    /// Stop monitoring
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        onDownloadsComplete = nil
    }

    private func checkDownloads() {
        let currentlyHasDownloads = hasActiveDownloads()

        // If we previously had downloads but now don't, downloads are complete
        if lastCheckHadDownloads && !currentlyHasDownloads {
            onDownloadsComplete?()
        }

        lastCheckHadDownloads = currentlyHasDownloads
    }

    /// Check if there are any active downloads
    func hasActiveDownloads() -> Bool {
        for path in downloadPaths {
            if hasPartialFilesIn(directory: path) {
                return true
            }
        }
        return false
    }

    private func hasPartialFilesIn(directory: URL) -> Bool {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return false
        }

        let now = Date()
        let recentThreshold: TimeInterval = 300 // 5 minutes

        for fileURL in contents {
            let ext = fileURL.pathExtension.lowercased()

            // Check for partial download extensions
            if partialExtensions.contains(ext) {
                // Verify the file was recently modified (active download)
                if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
                   let modDate = attrs[.modificationDate] as? Date,
                   now.timeIntervalSince(modDate) < recentThreshold {
                    return true
                }
            }
        }

        return false
    }
}
