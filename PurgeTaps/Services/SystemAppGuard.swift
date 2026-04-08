import Foundation

enum SystemAppGuard {
    static func isRemovalBlocked(bundleIdentifier: String, bundleURL: URL) -> Bool {
        let id = bundleIdentifier.lowercased()
        if id.hasPrefix("com.apple.") {
            return true
        }

        let path = bundleURL.path
        let blockedPrefixes = [
            "/System/",
            "/usr/",
            "/bin/",
            "/sbin/",
            "/Library/Apple/",
            "/System/Volumes/Preboot/",
            "/System/Volumes/Data/System/"
        ]
        if blockedPrefixes.contains(where: { path.hasPrefix($0) }) {
            return true
        }

        if path.hasPrefix("/Applications/") {
            let name = bundleURL.deletingPathExtension().lastPathComponent
            let systemNames: Set<String> = [
                "Safari", "Finder", "System Settings", "System Preferences",
                "Mail", "Messages", "Photos", "Music", "TV", "News", "Stocks",
                "App Store", "Calendar", "Contacts", "Reminders", "Notes",
                "FaceTime", "Maps", "Home", "Books", "Podcasts", "VoiceMemos",
                "Preview", "TextEdit", "QuickTime Player", "Screenshot", "Font Book",
                "ColorSync Utility", "Digital Color Meter", "Grab", "Grapher",
                "Image Capture", "Keychain Access", "Migration Assistant",
                "Script Editor", "Terminal", "Activity Monitor", "AirPort Utility",
                "Audio MIDI Setup", "Bluetooth File Exchange", "Boot Camp Assistant",
                "Console", "Disk Utility", "System Information"
            ]
            if systemNames.contains(name) && id.hasPrefix("com.apple") {
                return true
            }
        }

        return false
    }
}
