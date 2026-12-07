import SwiftUI

/// Schwebende Tab-Leiste mit großem „+“ in der Mitte für schnelles Erfassen.
struct FloatingTabBar: View {
    @Binding var selection: AppTab
    var onPlus: () -> Void

    static let height: CGFloat = 68

    var body: some View {
        HStack(spacing: 0) {
            item(.today)
            item(.training)
            plusButton
            item(.nutrition)
            item(.progress)
        }
        .padding(.horizontal, Spacing.s)
        .frame(height: Self.height)
        .background(
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(Capsule(style: .continuous).fill(Theme.card.opacity(0.75)))
                .overlay(Capsule(style: .continuous).strokeBorder(Theme.stroke.opacity(0.5), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.35), radius: 20, y: 8)
        )
        .padding(.horizontal, Spacing.l)
    }

    private func item(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            guard selection != tab else { return }
            Haptics.selection()
            withAnimation(.snappy(duration: 0.25)) { selection = tab }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .font(.system(size: 19, weight: isSelected ? .bold : .medium))
                    .symbolEffect(.bounce, value: isSelected)
                Text(tab.title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textTertiary)
            .frame(maxWidth: .infinity, minHeight: Metrics.minTap)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var plusButton: some View {
        Button {
            Haptics.tap()
            onPlus()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(Theme.onPrimary)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Theme.primaryFill))
        }
        .buttonStyle(PressScaleStyle())
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Schnell erfassen")
    }
}

/// Leichtes Eindrücken beim Tippen.
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

extension View {
    /// Platz unten freihalten, damit Inhalte nicht unter der schwebenden Tab-Leiste verschwinden.
    func floatingTabBarInset() -> some View {
        safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: FloatingTabBar.height + Spacing.s)
        }
    }
}
