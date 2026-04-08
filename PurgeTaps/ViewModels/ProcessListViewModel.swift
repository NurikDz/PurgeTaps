import Darwin
import Foundation

enum ProcessListSort: Int, CaseIterable {
    case cpu
    case memory
    case name
}

enum ProcessActivityFilter: Int, CaseIterable {
    case all
    /// Processes using at least ~0.5% of one CPU core during the sample window.
    case busy
}

final class ProcessListViewModel: ObservableObject {
    @Published private(set) var processes: [RunningProcessSnapshot] = []
    @Published var searchText = ""
    @Published var showAllProcesses = false
    @Published var sortOption: ProcessListSort = .cpu
    @Published var activityFilter: ProcessActivityFilter = .all
    @Published private(set) var isLoading = false
    @Published var confirmKill: RunningProcessSnapshot?
    @Published var lastError: String?

    var displayedProcesses: [RunningProcessSnapshot] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        var list: [RunningProcessSnapshot]
        if q.isEmpty {
            list = processes
        } else {
            list = processes.filter {
                $0.name.localizedCaseInsensitiveContains(q)
                    || "\($0.pid)".contains(q)
                    || $0.path.localizedCaseInsensitiveContains(q)
            }
        }

        if activityFilter == .busy {
            list = list.filter { $0.cpuPercent >= 0.5 }
        }

        switch sortOption {
        case .name:
            return list.sorted { lhs, rhs in
                let c = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                if c == .orderedSame { return lhs.pid < rhs.pid }
                return c == .orderedAscending
            }
        case .cpu:
            return list.sorted { lhs, rhs in
                if lhs.cpuPercent != rhs.cpuPercent {
                    return lhs.cpuPercent > rhs.cpuPercent
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        case .memory:
            return list.sorted { lhs, rhs in
                if lhs.residentMemoryBytes != rhs.residentMemoryBytes {
                    return lhs.residentMemoryBytes > rhs.residentMemoryBytes
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }

    init() {
        refresh()
    }

    func refresh() {
        let showAll = showAllProcesses
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isLoading = true
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self else { return }
                let rows = ProcessEnumerator.snapshotWithMetrics(showAllProcesses: showAll)
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.processes = rows.map { $0.withResolvedIcon() }
                    self.isLoading = false
                }
            }
        }
    }

    func onToggleScope() {
        refresh()
    }

    func requestKill(_ process: RunningProcessSnapshot) {
        if ProcessKillGuard.isBlocked(pid: process.pid, name: process.name, path: process.path) {
            lastError = L10n.tr("purge.proc.blocked")
            return
        }
        confirmKill = process
    }

    func kill(_ process: RunningProcessSnapshot, force: Bool) {
        if ProcessKillGuard.isBlocked(pid: process.pid, name: process.name, path: process.path) {
            lastError = L10n.tr("purge.proc.blocked")
            confirmKill = nil
            return
        }
        do {
            try ProcessTerminationService.signal(pid: process.pid, force: force)
            confirmKill = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.refresh()
            }
        } catch let error as ProcessTerminationService.SignalError {
            switch error {
            case .killFailed(let code):
                lastError = String(format: L10n.tr("purge.proc.error_sig"), code)
            }
        } catch {
            lastError = error.localizedDescription
        }
    }
}
