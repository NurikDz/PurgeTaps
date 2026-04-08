import Foundation

final class UninstallerViewModel: ObservableObject {
    @Published private(set) var applications: [InstalledApplication] = []
    @Published var searchText = ""
    @Published private(set) var isLoading = false
    @Published var alert: UninstallerAlert?

    var filteredApplications: [InstalledApplication] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return applications }
        return applications.filter {
            $0.displayName.localizedCaseInsensitiveContains(q)
                || $0.bundleIdentifier.localizedCaseInsensitiveContains(q)
                || $0.bundleURL.path.localizedCaseInsensitiveContains(q)
        }
    }

    func load() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isLoading = true
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self else { return }
                let apps = InstalledAppsScanner.scan()
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.applications = apps
                    self.isLoading = false
                }
            }
        }
    }

    func preview(for app: InstalledApplication) -> PurgePreview {
        AppPurgeService.buildPreview(for: app)
    }

    func canRemove(_ app: InstalledApplication) -> Bool {
        !SystemAppGuard.isRemovalBlocked(bundleIdentifier: app.bundleIdentifier, bundleURL: app.bundleURL)
    }

    func remove(app: InstalledApplication, preview: PurgePreview) {
        guard canRemove(app) else {
            alert = .blocked
            return
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            do {
                try AppPurgeService.executePurge(preview: preview)
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.load()
                    self.alert = .done
                }
            } catch {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.alert = .failed(error.localizedDescription)
                }
            }
        }
    }
}

enum UninstallerAlert: Identifiable {
    case blocked
    case done
    case failed(String)

    var id: String {
        switch self {
        case .blocked: return "blocked"
        case .done: return "done"
        case .failed(let message): return "failed-\(message)"
        }
    }
}
