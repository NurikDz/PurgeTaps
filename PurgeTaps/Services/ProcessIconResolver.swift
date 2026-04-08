import AppKit
import Foundation

/// Resolves icons on the **main thread** only. `NSWorkspace` / Launch Services (`_CSStore`) are not safe to
/// call from background queues and can log catalog errors or return broken template images.
enum ProcessIconResolver {
    private static let cache = NSCache<NSString, NSImage>()
    private static let iconPointSize: CGFloat = 28

    static func icon(forProcessPath path: String) -> NSImage? {
        guard !path.isEmpty else { return nil }
        precondition(Thread.isMainThread, "ProcessIconResolver.icon must run on the main thread")

        let key = cacheKey(for: path) as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let targetPath = containingAppBundlePath(path) ?? path
        let raw = NSWorkspace.shared.icon(forFile: targetPath)
        let baked = rasterizeIcon(raw, pointSize: iconPointSize)
        baked.isTemplate = false
        cache.setObject(baked, forKey: key)
        return baked
    }

    private static func cacheKey(for path: String) -> String {
        containingAppBundlePath(path) ?? path
    }

    /// Flatten template / catalog-backed icons into a plain bitmap `NSImage` for SwiftUI.
    private static func rasterizeIcon(_ source: NSImage, pointSize: CGFloat) -> NSImage {
        let target = NSSize(width: pointSize, height: pointSize)
        guard source.size.width > 0, source.size.height > 0 else {
            source.size = target
            source.isTemplate = false
            return source
        }

        let image = NSImage(size: target, flipped: false) { bounds in
            source.draw(
                in: bounds,
                from: NSRect(origin: .zero, size: source.size),
                operation: .copy,
                fraction: 1.0,
                respectFlipped: true,
                hints: [.interpolation: NSImageInterpolation.high]
            )
            return true
        }
        image.isTemplate = false
        return image
    }

    private static func containingAppBundlePath(_ path: String) -> String? {
        var url = URL(fileURLWithPath: path)
        if url.pathExtension.lowercased() == "app" {
            return url.path
        }
        while url.path != "/" {
            url.deleteLastPathComponent()
            if url.pathExtension.lowercased() == "app" {
                return url.path
            }
        }
        return nil
    }
}

extension RunningProcessSnapshot {
    /// Must be called on the main thread (see `ProcessIconResolver`).
    func withResolvedIcon() -> RunningProcessSnapshot {
        RunningProcessSnapshot(
            pid: pid,
            name: name,
            path: path,
            uid: uid,
            cpuPercent: cpuPercent,
            residentMemoryBytes: residentMemoryBytes,
            icon: ProcessIconResolver.icon(forProcessPath: path)
        )
    }
}
