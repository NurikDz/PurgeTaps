import AppKit
import SwiftUI

struct UninstallerPanelView: View {
    @EnvironmentObject private var viewModel: UninstallerViewModel
    @State private var pending: PendingRemoval?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PurgeSearchField(
                text: $viewModel.searchText,
                placeholder: L10n.tr("purge.search.apps")
            )

            if viewModel.isLoading {
                Spacer(minLength: 0)
                ProgressView()
                    .progressViewStyle(.circular)
                    .scaleEffect(1.1)
                    .tint(.white)
                    .frame(maxWidth: .infinity)
                Text(L10n.tr("purge.uninstall.loading"))
                    .font(.caption.weight(.medium))
                    .foregroundColor(.white.opacity(0.55))
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else if viewModel.filteredApplications.isEmpty {
                Spacer(minLength: 0)
                Text(L10n.tr("purge.uninstall.empty"))
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [
                            GridItem(.adaptive(minimum: 96), spacing: 14)
                        ],
                        spacing: 14
                    ) {
                        ForEach(viewModel.filteredApplications) { app in
                            AppTile(app: app, enabled: viewModel.canRemove(app)) {
                                pending = PendingRemoval(app: app, preview: viewModel.preview(for: app))
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .onAppear { viewModel.load() }
        .sheet(item: $pending) { item in
            RemovalConfirmSheet(
                appName: item.app.displayName,
                paths: uniquedPaths([item.preview.bundleURL.path] + item.preview.paths.map(\.path)),
                onCancel: { pending = nil },
                onConfirm: {
                    viewModel.remove(app: item.app, preview: item.preview)
                    pending = nil
                }
            )
        }
        .alert(item: $viewModel.alert) { alert in
            switch alert {
            case .blocked:
                return Alert(
                    title: Text(L10n.tr("purge.uninstall.blocked_system")),
                    dismissButton: .default(Text(L10n.tr("purge.uninstall.button_cancel"))) {
                        viewModel.alert = nil
                    }
                )
            case .done:
                return Alert(
                    title: Text(L10n.tr("purge.uninstall.success_title")),
                    message: Text(L10n.tr("purge.uninstall.success_message")),
                    dismissButton: .default(Text(L10n.tr("purge.uninstall.done_ok"))) {
                        viewModel.alert = nil
                    }
                )
            case .failed(let message):
                return Alert(
                    title: Text(L10n.tr("purge.error.generic")),
                    message: Text(message),
                    dismissButton: .default(Text(L10n.tr("purge.uninstall.done_ok"))) {
                        viewModel.alert = nil
                    }
                )
            }
        }
    }
}

private func uniquedPaths(_ paths: [String]) -> [String] {
    var seen = Set<String>()
    return paths.filter { seen.insert($0).inserted }
}

private struct PendingRemoval: Identifiable {
    let id = UUID()
    let app: InstalledApplication
    let preview: PurgePreview
}

private struct AppTile: View {
    let app: InstalledApplication
    let enabled: Bool
    let onTap: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                Group {
                    if let icon = app.icon {
                        Image(nsImage: icon)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                    } else {
                        Image(systemName: "app.fill")
                            .font(.system(size: 36))
                            .foregroundColor(.white.opacity(0.45))
                    }
                }
                .frame(width: 56, height: 56)

                Text(app.displayName)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(enabled ? 0.92 : 0.35))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 112)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(hovered ? 0.35 : 0.14), lineWidth: 1)
                    )
            )
            .scaleEffect(hovered && enabled ? 1.02 : 1)
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hovering in
            hovered = hovering
        }
    }
}

private struct RemovalConfirmSheet: View {
    let appName: String
    let paths: [String]
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(String(format: L10n.tr("purge.uninstall.confirm_title"), appName))
                .font(.system(size: 17, weight: .bold, design: .rounded))

            Text(L10n.tr("purge.uninstall.confirm_message"))
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundColor(.secondary)

            Text(L10n.tr("purge.uninstall.preview_title"))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(paths, id: \.self) { path in
                        Text(path)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.primary.opacity(0.85))
                            .textSelection(.enabled)
                    }
                }
            }
            .frame(maxHeight: 220)
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .textBackgroundColor)))

            HStack {
                Spacer()
                Button(L10n.tr("purge.uninstall.button_cancel"), action: onCancel)
                Button(L10n.tr("purge.uninstall.button_remove"), role: .destructive, action: onConfirm)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 420)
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
