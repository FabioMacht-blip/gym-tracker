import SwiftUI

/// Drehrad zum genauen Einstellen (wie die Krone der Apple Watch): waagerechte Skala, 1 Schritt pro Strich,
/// spürbares Klicken bei jedem Strich. Wischen dreht, die Mitte zeigt den Wert.
struct RulerDial: View {
    @Binding var value: Double
    var range: ClosedRange<Int>
    var tint: Color = Theme.accent
    /// Lange Striche alle … Schritte (mit Zahl).
    var majorEvery = 10

    @State private var position: Int?
    private let spacing: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(range, id: \.self) { index in
                        tick(index)
                            .frame(width: spacing, height: 64)
                            .id(index)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, max(geo.size.width / 2 - spacing / 2, 0), for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position, anchor: .center)
            .mask(
                LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.2),
                    .init(color: .black, location: 0.8),
                    .init(color: .clear, location: 1)
                ], startPoint: .leading, endPoint: .trailing)
            )
            .overlay(alignment: .top) {
                Capsule()
                    .fill(tint)
                    .frame(width: 4, height: 31)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: 64)
        .sensoryFeedback(.selection, trigger: position)
        .onAppear { position = clamped(value) }
        .onChange(of: position) { _, newValue in
            guard let newValue, Double(newValue) != value else { return }
            value = Double(newValue)
        }
        .onChange(of: value) { _, newValue in
            let target = clamped(newValue)
            if target != position { position = target }
        }
        .accessibilityElement()
        .accessibilityLabel("Drehrad")
        .accessibilityValue(Fmt.number(value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = Double(min(clamped(value) + 1, range.upperBound))
            case .decrement: value = Double(max(clamped(value) - 1, range.lowerBound))
            @unknown default: break
            }
        }
    }

    private func clamped(_ value: Double) -> Int {
        min(max(Int(value.rounded()), range.lowerBound), range.upperBound)
    }

    private func tick(_ index: Int) -> some View {
        let isMajor = index % majorEvery == 0
        let isHalf = !isMajor && majorEvery % 2 == 0 && index % (majorEvery / 2) == 0
        return VStack(spacing: 4) {
            Capsule()
                .fill(isMajor ? Theme.textPrimary : Theme.textTertiary)
                .frame(width: isMajor ? 2 : 1.5, height: isMajor ? 30 : (isHalf ? 22 : 14))
                .frame(height: 30, alignment: .top)
            if isMajor {
                Text("\(index)")
                    .font(.number(11, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize()
            }
            Spacer(minLength: 0)
        }
    }
}

#Preview {
    RulerDial(value: .constant(137), range: 0...1000)
        .padding()
        .background(Theme.card)
        .preferredColorScheme(.dark)
}
