import AppKit
import SwiftUI

final class MenuBarPanelController {
    private static let panelWidth: CGFloat = 560
    private static let panelHeight: CGFloat = 640

    private var panel: NSPanel?
    private weak var appState: AppState?
    private weak var uninstallerViewModel: UninstallerViewModel?
    private weak var processListViewModel: ProcessListViewModel?

    init(
        appState: AppState,
        uninstallerViewModel: UninstallerViewModel,
        processListViewModel: ProcessListViewModel
    ) {
        self.appState = appState
        self.uninstallerViewModel = uninstallerViewModel
        self.processListViewModel = processListViewModel
    }

    func toggle(relativeTo statusButton: NSStatusBarButton?) {
        if let panel, panel.isVisible {
            closePanel()
            return
        }
        showPanel(relativeTo: statusButton)
    }

    func closePanel() {
        panel?.orderOut(nil)
        panel = nil
    }

    private func showPanel(relativeTo statusButton: NSStatusBarButton?) {
        guard let appState, let uninstallerViewModel, let processListViewModel else { return }

        let content = RootPanelView()
            .environmentObject(appState)
            .environmentObject(uninstallerViewModel)
            .environmentObject(processListViewModel)

        let hosting = NSHostingView(rootView: content)
        let frame = NSRect(x: 0, y: 0, width: Self.panelWidth, height: Self.panelHeight)

        let container = NSView(frame: frame)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: container.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        let panel = KeyablePanel(
            contentRect: frame,
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.hidesOnDeactivate = false
        panel.setContentSize(frame.size)
        panel.contentView = container

        self.panel = panel

        DispatchQueue.main.async { [weak self] in
            guard let self, let panel = self.panel else { return }
            if let button = statusButton, let window = button.window {
                let rect = window.convertToScreen(button.frame)
                let size = panel.frame.size
                let x = rect.midX - size.width / 2
                let y = rect.minY - size.height - 6
                panel.setFrameOrigin(NSPoint(x: x, y: y))
            } else {
                panel.center()
            }
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

/// Panel that can become key so text fields work when opened from the menu bar.
private final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
