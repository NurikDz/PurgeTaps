import AppKit
import Foundation

struct InstalledApplication: Identifiable {
    var id: String { bundleURL.path }

    let displayName: String
    let bundleIdentifier: String
    let bundleURL: URL
    let icon: NSImage?

    var sanitizedName: String {
        displayName.replacingOccurrences(of: ".app", with: "", options: .caseInsensitive)
    }
}

extension InstalledApplication: Hashable {
    static func == (lhs: InstalledApplication, rhs: InstalledApplication) -> Bool {
        lhs.bundleURL == rhs.bundleURL
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(bundleURL.path)
    }
}

enum InstalledAppsScanner {
    private static let fm = FileManager.default

    static func scan() -> [InstalledApplication] {
        let roots = applicationRoots()
        var seen: Set<String> = []
        var result: [InstalledApplication] = []

        for root in roots {
            guard let urls = try? fm.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for url in urls where url.pathExtension.lowercased() == "app" {
                let path = url.path
                guard seen.insert(path).inserted else { continue }
                if let app = makeApplication(at: url) {
                    result.append(app)
                }
            }
        }

        return result.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    private static func applicationRoots() -> [URL] {
        var roots: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true)
        ]
        let userApps = fm.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications", isDirectory: true)
        if fm.fileExists(atPath: userApps.path) {
            roots.append(userApps)
        }
        return roots
    }

    private static func makeApplication(at url: URL) -> InstalledApplication? {
        let bundle = Bundle(url: url)
        let nameFromPlist =
            bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String
        let displayName = nameFromPlist?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            ?? url.deletingPathExtension().lastPathComponent

        let bundleID = bundle?.bundleIdentifier ?? ""
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 64, height: 64)

        return InstalledApplication(
            displayName: displayName,
            bundleIdentifier: bundleID,
            bundleURL: url,
            icon: icon
        )
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
