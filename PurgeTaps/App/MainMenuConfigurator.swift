import AppKit

/// LSUIElement / menu-bar apps still use `NSTextField` (via SwiftUI). Those fields install Font, Spelling,
/// and other submenus that expect a real `NSApp.mainMenu` graph. SwiftUI’s minimal `Settings` scene can
/// leave an empty parent menu and triggers "Internal inconsistency in menus" in the console.
enum MainMenuConfigurator {
    static func installStandardMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu

        let appName =
            Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? "PurgeTaps"

        appItem.title = appName
        appMenu.addItem(withTitle: String(format: L10n.tr("purge.menu.about"), appName), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: String(format: L10n.tr("purge.menu.hide"), appName), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = NSMenuItem(
            title: L10n.tr("purge.menu.hide_others"),
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthers)
        appMenu.addItem(withTitle: L10n.tr("purge.menu.show_all"), action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: String(format: L10n.tr("purge.menu.quit"), appName), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let editItem = NSMenuItem(title: L10n.tr("purge.menu.edit"), action: nil, keyEquivalent: "")
        main.addItem(editItem)
        let editMenu = NSMenu(title: L10n.tr("purge.menu.edit"))
        editItem.submenu = editMenu

        editMenu.addItem(withTitle: L10n.tr("purge.menu.undo"), action: NSSelectorFromString("undo:"), keyEquivalent: "z")
        editMenu.addItem(withTitle: L10n.tr("purge.menu.redo"), action: NSSelectorFromString("redo:"), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: L10n.tr("purge.menu.cut"), action: NSSelectorFromString("cut:"), keyEquivalent: "x")
        editMenu.addItem(withTitle: L10n.tr("purge.menu.copy"), action: NSSelectorFromString("copy:"), keyEquivalent: "c")
        editMenu.addItem(withTitle: L10n.tr("purge.menu.paste"), action: NSSelectorFromString("paste:"), keyEquivalent: "v")
        editMenu.addItem(withTitle: L10n.tr("purge.menu.select_all"), action: NSSelectorFromString("selectAll:"), keyEquivalent: "a")

        let formatItem = NSMenuItem(title: L10n.tr("purge.menu.format"), action: nil, keyEquivalent: "")
        main.addItem(formatItem)
        let formatMenu = NSMenu(title: L10n.tr("purge.menu.format"))
        formatItem.submenu = formatMenu

        if let fontSubmenu = NSFontManager.shared.fontMenu(true) {
            detachFromParentMenuIfNeeded(fontSubmenu)
            let fontItem = NSMenuItem(title: L10n.tr("purge.menu.font"), action: nil, keyEquivalent: "")
            fontItem.submenu = fontSubmenu
            formatMenu.addItem(fontItem)
        }

        NSApp.mainMenu = main
    }

    /// `NSFontManager` returns a shared Font menu; it cannot be made a submenu twice while still attached elsewhere.
    private static func detachFromParentMenuIfNeeded(_ submenu: NSMenu) {
        guard let parent = submenu.supermenu else { return }
        for item in parent.items where item.submenu === submenu {
            item.submenu = nil
            return
        }
    }
}
