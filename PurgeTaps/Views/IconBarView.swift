import SwiftUI

struct IconBarView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 12) {
            IconBarButton(
                systemName: "trash.fill",
                title: L10n.tr("purge.nav.apps"),
                isSelected: appState.selectedTab == .uninstaller
            ) {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    appState.selectedTab = .uninstaller
                }
            }

            IconBarButton(
                systemName: "cpu.fill",
                title: L10n.tr("purge.nav.processes"),
                isSelected: appState.selectedTab == .processes
            ) {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    appState.selectedTab = .processes
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                )
        )
    }
}

private struct IconBarButton: View {
    let systemName: String
    let title: String
    let isSelected: Bool
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(isSelected ? Color(red: 0.45, green: 0.95, blue: 0.95) : Color.white.opacity(0.65))
                    .scaleEffect(hovered ? 1.06 : 1)

                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(isSelected ? Color.white : Color.white.opacity(0.55))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        isSelected
                            ? LinearGradient(
                                colors: [
                                    Color.white.opacity(0.24),
                                    Color.white.opacity(0.06)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(
                                colors: [
                                    Color.white.opacity(hovered ? 0.14 : 0.06),
                                    Color.white.opacity(0.02)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(
                                Color.white.opacity(isSelected ? 0.38 : 0.14),
                                lineWidth: 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hovered = hovering
        }
    }
}
