import SwiftUI

struct HermesLogoMark: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.accent)
            Text("H")
                .font(.system(size: size * 0.56, weight: .heavy))
                .foregroundStyle(Theme.accentInk)
        }
        .frame(width: size, height: size)
    }
}

struct TopBar: View {
    let connectionState: ConnectionState
    let showBackButton: Bool
    var onBack: (() -> Void)?
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: 22) {
            if showBackButton, let onBack {
                Button {
                    onBack()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "chevron.left")
                        Text("Назад")
                    }
                }
                .buttonStyle(HermesButtonStyle(variant: .ghost))
            }

            HStack(spacing: 18) {
                HermesLogoMark(size: 56)

                Text("Hermes TV")
                    .font(Theme.headerTitleFont)
                    .foregroundStyle(Theme.textPrimary)
            }

            Spacer()

            HStack(spacing: 12) {
                Circle()
                    .fill(Theme.statusColor(for: connectionState))
                    .frame(width: 14, height: 14)
                    .shadow(
                        color: connectionState == .connected
                            ? Theme.statusConnected.opacity(0.75)
                            : .clear,
                        radius: 8,
                        x: 0,
                        y: 0
                    )

                Text(connectionState.displayTitle)
                    .font(Theme.statusFont)
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.panel.opacity(0.86))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Theme.borderSubtle, lineWidth: 1.5)
            )

            Button {
                onOpenSettings()
            } label: {
                Image(systemName: "gearshape.fill")
                    .accessibilityLabel("Настройки")
            }
            .buttonStyle(HermesButtonStyle(variant: .iconCircle))
        }
    }
}
