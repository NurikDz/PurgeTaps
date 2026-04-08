import AppKit
import Foundation

struct PurgePreview {
    let bundleURL: URL
    let paths: [URL]
}

enum AppPurgeService {
    private static let fm = FileManager.default

    static func buildPreview(for app: InstalledApplication) -> PurgePreview {
        let home = fm.homeDirectoryForCurrentUser
        let library = home.appendingPathComponent("Library", isDirectory: true)
        let keys = purgeKeyCandidates(for: app)
        let bid = app.bundleIdentifier

        var urls: [URL] = []
        func addIfExists(_ url: URL) {
            if fm.fileExists(atPath: url.path) {
                urls.append(url)
            }
        }

        for key in keys {
            addIfExists(library.appendingPathComponent("Caches/\(key)", isDirectory: true))
            addIfExists(library.appendingPathComponent("Caches/\(key).cache", isDirectory: false))
            addIfExists(library.appendingPathComponent("Application Support/\(key)", isDirectory: true))
            addIfExists(library.appendingPathComponent("Preferences/\(key).plist", isDirectory: false))
            addIfExists(library.appendingPathComponent("Logs/\(key)", isDirectory: true))
            addIfExists(
                library
                    .appendingPathComponent("Saved Application State/\(key).savedState", isDirectory: true)
            )
            let webKit = library.appendingPathComponent("WebKit", isDirectory: true)
            addIfExists(webKit.appendingPathComponent(key, isDirectory: true))
        }

        if !bid.isEmpty {
            addIfExists(library.appendingPathComponent("Containers/\(bid)", isDirectory: true))
        }

        discoverRelatedFolders(
            base: library.appendingPathComponent("Application Support", isDirectory: true),
            keys: keys,
            addIfExists: addIfExists
        )
        discoverRelatedFolders(
            base: library.appendingPathComponent("Caches", isDirectory: true),
            keys: keys,
            addIfExists: addIfExists
        )
        discoverRelatedFolders(
            base: library.appendingPathComponent("Logs", isDirectory: true),
            keys: keys,
            addIfExists: addIfExists
        )
        let webKitRoot = library.appendingPathComponent("WebKit", isDirectory: true)
        discoverRelatedFolders(
            base: webKitRoot,
            keys: keys,
            addIfExists: addIfExists
        )

        discoverPreferencesPlists(in: library.appendingPathComponent("Preferences", isDirectory: false), keys: keys, addIfExists: addIfExists)

        if !bid.isEmpty {
            discoverGroupContainers(library: library, bundleId: bid, keys: keys, addIfExists: addIfExists)
        }

        var uniqueURLs: [URL] = []
        var seenPaths = Set<String>()
        for url in urls where seenPaths.insert(url.path).inserted {
            uniqueURLs.append(url)
        }
        uniqueURLs.sort { $0.path < $1.path }
        return PurgePreview(bundleURL: app.bundleURL, paths: uniqueURLs)
    }

    /// Names developers actually use on disk (often ≠ bundle id). Includes bundle segments like `openai`, `codex`.
    private static func purgeKeyCandidates(for app: InstalledApplication) -> [String] {
        var raw: [String] = [
            app.bundleIdentifier,
            app.displayName,
            app.sanitizedName,
            app.bundleURL.deletingPathExtension().lastPathComponent
        ]

        if let b = Bundle(url: app.bundleURL) {
            if let exec = b.object(forInfoDictionaryKey: "CFBundleExecutable") as? String {
                raw.append(exec)
            }
            if let bn = b.object(forInfoDictionaryKey: "CFBundleName") as? String {
                raw.append(bn)
            }
        }

        for part in app.bundleIdentifier.split(separator: ".") {
            let s = String(part)
            if s.count >= 4, s != "app", s != "apps" {
                raw.append(s)
            }
        }

        var collapsed: [String] = []
        var seen = Set<String>()
        for item in raw {
            let t = item.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { continue }
            if seen.insert(t).inserted { collapsed.append(t) }
            let spaced = t.replacingOccurrences(of: " ", with: "")
            if spaced != t, spaced.count >= 3, seen.insert(spaced).inserted {
                collapsed.append(spaced)
            }
        }
        return collapsed
    }

    /// Picks sibling folders named like `Codex`, `Codex Helper`, `openai-*`, etc.
    private static func discoverRelatedFolders(
        base: URL,
        keys: [String],
        addIfExists: (URL) -> Void
    ) {
        guard let items = try? fm.contentsOfDirectory(
            at: base,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        for url in items {
            let name = url.lastPathComponent
            guard keys.contains(where: { folderName(name, relatesToKey: $0) }) else { continue }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                addIfExists(url)
            }
        }
    }

    private static func folderName(_ folder: String, relatesToKey key: String) -> Bool {
        let f = folder.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        let k = key.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        guard k.count >= 3 else { return false }
        if f == k { return true }
        guard f.hasPrefix(k), f.count > k.count else { return false }
        let idx = f.index(f.startIndex, offsetBy: k.count)
        guard let scalar = f[idx].unicodeScalars.first else { return true }
        return !CharacterSet.alphanumerics.contains(scalar)
    }

    private static func discoverPreferencesPlists(
        in prefsDir: URL,
        keys: [String],
        addIfExists: (URL) -> Void
    ) {
        guard let items = try? fm.contentsOfDirectory(
            at: prefsDir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return }

        for url in items where url.pathExtension.lowercased() == "plist" {
            let base = url.deletingPathExtension().lastPathComponent.lowercased()
            guard keys.contains(where: { key in
                let k = key.lowercased()
                guard k.count >= 4 else { return false }
                if base == k { return true }
                if base.hasPrefix(k + ".") { return true }
                if base.hasSuffix(".\(k)") { return true }
                if base.contains(".\(k).") { return true }
                return false
            }) else { continue }
            addIfExists(url)
        }
    }

    private static func discoverGroupContainers(
        library: URL,
        bundleId: String,
        keys: [String],
        addIfExists: (URL) -> Void
    ) {
        let gc = library.appendingPathComponent("Group Containers", isDirectory: true)
        guard let items = try? fm.contentsOfDirectory(
            at: gc,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let bidLower = bundleId.lowercased()
        for url in items {
            let name = url.lastPathComponent
            let lower = name.lowercased()
            if lower.contains(bidLower) {
                addIfExists(url)
                continue
            }
            if lower.hasPrefix("group.") {
                let rest = String(lower.dropFirst("group.".count))
                if rest == bidLower || bidLower.hasSuffix(rest) || rest.split(separator: ".").contains(where: { bidLower.hasSuffix(String($0)) }) {
                    addIfExists(url)
                    continue
                }
            }
            if keys.contains(where: { key in
                let k = key.lowercased()
                guard k.count >= 5 else { return false }
                return lower.contains(k)
            }) {
                addIfExists(url)
            }
        }
    }

    static func executePurge(preview: PurgePreview) throws {
        var deleted = Set<String>()
        for url in preview.paths {
            guard deleted.insert(url.path).inserted else { continue }
            try? fm.removeItem(at: url)
        }
        try moveBundleToTrash(preview.bundleURL)
    }

    private static func moveBundleToTrash(_ bundleURL: URL) throws {
        guard fm.fileExists(atPath: bundleURL.path) else { return }

        // Prefer FileManager.trashItem — NSWorkspace.recycle can trigger Finder metadata writes
        // (e.g. ~/.Trash/.DS_Store) that fail with EPERM in some environments.
        do {
            try fm.trashItem(at: bundleURL, resultingItemURL: nil)
            if !fm.fileExists(atPath: bundleURL.path) { return }
        } catch { }

        do {
            try moveIntoUserTrashFolder(from: bundleURL)
            if !fm.fileExists(atPath: bundleURL.path) { return }
        } catch { }

        try trashApplicationBundleViaFinder(bundleURL)
    }

    /// Finder often still has permission when direct moves fail (e.g. root-owned `.app` in `/Applications`).
    private static func trashApplicationBundleViaFinder(_ bundleURL: URL) throws {
        guard finderTrashIsAllowed(for: bundleURL) else {
            throw NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteNoPermissionError,
                userInfo: [NSLocalizedDescriptionKey: L10n.tr("purge.uninstall.trash_finder_denied")]
            )
        }

        let path = bundleURL.standardizedFileURL.path
        guard !path.contains("\n"), !path.contains("\r") else {
            throw NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteInvalidFileNameError,
                userInfo: [NSLocalizedDescriptionKey: L10n.tr("purge.uninstall.trash_finder_denied")]
            )
        }
        let escaped = path
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let source = """
        tell application "Finder"
            delete POSIX file "\(escaped)"
        end tell
        """

        guard let script = NSAppleScript(source: source) else {
            throw NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteUnknownError,
                userInfo: [NSLocalizedDescriptionKey: L10n.tr("purge.uninstall.trash_finder_denied")]
            )
        }

        var scriptError: NSDictionary?
        script.executeAndReturnError(&scriptError)
        if let scriptError, scriptError.count > 0 {
            let message = (scriptError[NSAppleScript.errorMessage] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let description: String
            if let message, !message.isEmpty {
                description = message
            } else {
                description = L10n.tr("purge.uninstall.trash_finder_denied")
            }
            throw NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteNoPermissionError,
                userInfo: [NSLocalizedDescriptionKey: description]
            )
        }

        for _ in 0..<30 where fm.fileExists(atPath: bundleURL.path) {
            Thread.sleep(forTimeInterval: 0.1)
        }

        if fm.fileExists(atPath: bundleURL.path) {
            throw NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteNoPermissionError,
                userInfo: [NSLocalizedDescriptionKey: L10n.tr("purge.uninstall.trash_finder_denied")]
            )
        }
    }

    private static func finderTrashIsAllowed(for bundleURL: URL) -> Bool {
        let path = bundleURL.standardizedFileURL.path
        guard path.hasSuffix(".app"), !path.contains("/../") else { return false }
        if path.hasPrefix("/System/Applications/") { return false }
        if path.hasPrefix("/Applications/") { return true }
        let userApps = fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true).path
        return path.hasPrefix(userApps + "/")
    }

    private static func moveIntoUserTrashFolder(from url: URL) throws {
        let trash = fm.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
        try fm.createDirectory(at: trash, withIntermediateDirectories: true)

        let baseName = url.lastPathComponent
        var dest = trash.appendingPathComponent(baseName)
        var index = 1
        while fm.fileExists(atPath: dest.path) {
            let stem = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension
            let suffix: String
            if ext.isEmpty {
                suffix = " \(index)"
            } else {
                suffix = " \(index).\(ext)"
            }
            dest = trash.appendingPathComponent("\(stem)\(suffix)")
            index += 1
        }
        try fm.moveItem(at: url, to: dest)
    }
}

