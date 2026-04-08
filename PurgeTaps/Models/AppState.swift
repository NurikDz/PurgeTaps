import SwiftUI

enum PurgePanelTab: Int, CaseIterable {
    case uninstaller
    case processes
}

final class AppState: ObservableObject {
    @Published var selectedTab: PurgePanelTab = .uninstaller
}
