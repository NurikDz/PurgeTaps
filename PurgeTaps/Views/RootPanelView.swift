import SwiftUI

struct RootPanelView: View {
    private static let panelWidth: CGFloat = 560
    private static let panelHeight: CGFloat = 640

    @EnvironmentObject private var appState: AppState

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.08, green: 0.12, blue: 0.28).opacity(0.72),
                            Color(red: 0.03, green: 0.05, blue: 0.12).opacity(0.88)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            LiquidGlassBackground(cornerRadius: 22)

            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.5),
                            Color.white.opacity(0.1),
                            Color(red: 0.4, green: 0.85, blue: 1.0).opacity(0.35)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )

            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, 16)

                IconBarView()
                    .padding(.bottom, 12)

                Text(sectionBlurb)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.58))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 14)

                Group {
                    switch appState.selectedTab {
                    case .uninstaller:
                        UninstallerPanelView()
                    case .processes:
                        ProcessPanelView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(20)
        }
        .frame(width: Self.panelWidth, height: Self.panelHeight)
    }

    private var sectionBlurb: String {
        switch appState.selectedTab {
        case .uninstaller:
            return L10n.tr("purge.section.apps")
        case .processes:
            return L10n.tr("purge.section.processes")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "leaf.circle.fill")
                    .font(.system(size: 26))
                    .foregroundColor(Color(red: 0.45, green: 0.95, blue: 0.85))
                Text("PurgeTaps")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            Text(L10n.tr("purge.header.subtitle"))
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
