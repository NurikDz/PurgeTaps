import SwiftUI

struct ProcessPanelView: View {
    @EnvironmentObject private var viewModel: ProcessListViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PurgeSearchField(
                text: $viewModel.searchText,
                placeholder: L10n.tr("purge.search.processes")
            )

            HStack(spacing: 10) {
                Picker("", selection: $viewModel.showAllProcesses) {
                    Text(L10n.tr("purge.proc.filter_mine")).tag(false)
                    Text(L10n.tr("purge.proc.filter_all")).tag(true)
                }
                .pickerStyle(.segmented)
                .frame(minWidth: 140)
                .onChange(of: viewModel.showAllProcesses) { _ in
                    DispatchQueue.main.async {
                        viewModel.onToggleScope()
                    }
                }

                Picker("", selection: $viewModel.activityFilter) {
                    Text(L10n.tr("purge.proc.activity_all")).tag(ProcessActivityFilter.all)
                    Text(L10n.tr("purge.proc.activity_busy")).tag(ProcessActivityFilter.busy)
                }
                .pickerStyle(.segmented)
                .frame(minWidth: 120)

                Picker("", selection: $viewModel.sortOption) {
                    Text(L10n.tr("purge.proc.sort_cpu")).tag(ProcessListSort.cpu)
                    Text(L10n.tr("purge.proc.sort_memory")).tag(ProcessListSort.memory)
                    Text(L10n.tr("purge.proc.sort_name")).tag(ProcessListSort.name)
                }
                .pickerStyle(.menu)
                .frame(width: 118, alignment: .leading)

                Spacer(minLength: 8)

                Button {
                    viewModel.refresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.9))
                        .frame(width: 40, height: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.white.opacity(0.12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(.plain)
                .help(L10n.tr("purge.proc.refresh"))
            }

            Text(L10n.tr("purge.proc.metrics_hint"))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.42))
                .fixedSize(horizontal: false, vertical: true)

            columnHeader

            if viewModel.isLoading {
                Spacer(minLength: 0)
                ProgressView()
                    .scaleEffect(1.05)
                    .tint(.white)
                Text(L10n.tr("purge.proc.sampling"))
                    .font(.caption.weight(.medium))
                    .foregroundColor(.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                Spacer(minLength: 0)
            } else if viewModel.displayedProcesses.isEmpty {
                Spacer(minLength: 0)
                Text(L10n.tr("purge.proc.empty"))
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.displayedProcesses) { process in
                            ProcessRowView(process: process) {
                                viewModel.requestKill(process)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .confirmationDialog(
            String(format: L10n.tr("purge.proc.confirm_title"), confirmName),
            isPresented: Binding(
                get: { viewModel.confirmKill != nil },
                set: { if !$0 { viewModel.confirmKill = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button(L10n.tr("purge.proc.stop")) {
                if let process = viewModel.confirmKill {
                    viewModel.kill(process, force: false)
                }
            }
            Button(L10n.tr("purge.proc.force"), role: .destructive) {
                if let process = viewModel.confirmKill {
                    viewModel.kill(process, force: true)
                }
            }
            Button(L10n.tr("purge.uninstall.button_cancel"), role: .cancel) {
                viewModel.confirmKill = nil
            }
        } message: {
            if let process = viewModel.confirmKill {
                Text(String(format: L10n.tr("purge.proc.confirm_message"), process.pid))
            }
        }
        .alert(isPresented: Binding(
            get: { viewModel.lastError != nil },
            set: { if !$0 { viewModel.lastError = nil } }
        )) {
            Alert(
                title: Text(L10n.tr("purge.error.generic")),
                message: Text(viewModel.lastError ?? ""),
                dismissButton: .default(Text(L10n.tr("purge.uninstall.done_ok"))) {
                    viewModel.lastError = nil
                }
            )
        }
    }

    private var confirmName: String {
        viewModel.confirmKill?.name ?? ""
    }

    private var columnHeader: some View {
        HStack(spacing: 8) {
            Text("")
                .frame(width: 28, alignment: .center)
            Text(L10n.tr("purge.proc.column_name"))
                .frame(width: 108, alignment: .leading)
            Text(L10n.tr("purge.proc.column_path"))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(L10n.tr("purge.proc.column_cpu"))
                .frame(width: 44, alignment: .trailing)
            Text(L10n.tr("purge.proc.column_mem"))
                .frame(width: 52, alignment: .trailing)
            Text(L10n.tr("purge.proc.column_pid"))
                .frame(width: 44, alignment: .trailing)
            Text(L10n.tr("purge.proc.kill"))
                .frame(width: 36, alignment: .trailing)
        }
        .font(.system(size: 10, weight: .semibold, design: .rounded))
        .foregroundColor(.white.opacity(0.52))
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
    }
}

private struct ProcessRowView: View {
    let process: RunningProcessSnapshot
    let onKill: () -> Void

    @State private var hovered = false

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let icon = process.icon {
                    Image(nsImage: icon)
                        .renderingMode(.original)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.35))
                }
            }
            .frame(width: 28, height: 28)

            Text(process.name)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.92))
                .lineLimit(1)
                .frame(width: 108, alignment: .leading)

            Text(shortPath(process.path))
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(.white.opacity(0.42))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(formatCPU(process.cpuPercent))
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(cpuColor(process.cpuPercent))
                .frame(width: 44, alignment: .trailing)

            Text(formatMem(process.residentMemoryBytes))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.68))
                .frame(width: 52, alignment: .trailing)

            Text("\(process.pid)")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.72))
                .frame(width: 44, alignment: .trailing)

            Button(action: onKill) {
                Image(systemName: "xmark.octagon.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.orange)
            }
            .buttonStyle(.plain)
            .frame(width: 36, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(hovered ? 0.12 : 0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
        )
        .onHover { hovering in
            hovered = hovering
        }
    }

    private func shortPath(_ path: String) -> String {
        if path.isEmpty { return "—" }
        if path.count > 40 {
            let url = URL(fileURLWithPath: path)
            return "…/" + url.lastPathComponent
        }
        return path
    }

    private func formatCPU(_ value: Double) -> String {
        guard value.isFinite else { return "—" }
        if value < 0.05 && value > 0 { return "<0.1%" }
        if value == 0 { return "0%" }
        return String(format: "%.1f%%", min(value, 999))
    }

    private func cpuColor(_ value: Double) -> Color {
        if value >= 25 { return Color(red: 1, green: 0.45, blue: 0.4) }
        if value >= 5 { return Color(red: 1, green: 0.85, blue: 0.45) }
        return Color.white.opacity(0.72)
    }

    private func formatMem(_ bytes: UInt64) -> String {
        guard bytes > 0 else { return "—" }
        let f = ByteCountFormatter()
        f.allowedUnits = [.useKB, .useMB, .useGB]
        f.countStyle = .memory
        return f.string(fromByteCount: Int64(bytes))
    }
}

private struct PurgeSearchField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.white.opacity(0.55))
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .foregroundColor(.white)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                )
        )
    }
}
