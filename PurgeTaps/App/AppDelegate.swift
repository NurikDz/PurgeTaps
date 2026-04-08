import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var panelController: MenuBarPanelController?

    private let appState = AppState()
    private let uninstallerViewModel = UninstallerViewModel()
    private let processListViewModel = ProcessListViewModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSWindow.allowsAutomaticWindowTabbing = false

        panelController = MenuBarPanelController(
            appState: appState,
            uninstallerViewModel: uninstallerViewModel,
            processListViewModel: processListViewModel
        )

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "leaf.circle.fill", accessibilityDescription: "PurgeTaps")
        item.button?.imagePosition = .imageLeading
        item.button?.toolTip = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "PurgeTaps"
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        statusItem = item

        DispatchQueue.main.async {
            MainMenuConfigurator.installStandardMainMenu()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        panelController?.closePanel()
    }

    @objc private func togglePanel() {
        panelController?.toggle(relativeTo: statusItem?.button)
    }
}
