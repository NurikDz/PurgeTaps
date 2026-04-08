import SwiftUI

@main
struct PurgeTapsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // Minimal scene so SwiftUI owns the process entry point and wires AppDelegate.
        // (Re-install main menu on the next run-loop turn so it wins over SwiftUI’s stub.)
        Settings {
            EmptyView()
        }
    }
}
