import SwiftUI

// MARK: - Medaille

/// Glänzende Medaille für ein Abzeichen. Form je Kategorie, Metall je Stufe; gesperrt = grau mit Fortschrittsring.
struct MedalView: View {
    let badge: Badge
    var size: CGFloat = 76
    var showsProgress = true

    var body: some View {
        ZStack {
            if badge.isEarned {
                shape.fill(metal)
                    .shadow(color: glowColor.opacity(0.45), radius: size * 0.12)
                shape.inset(by: size * 0.07).fill(face)
                shape.inset(by: size * 0.07)
                    .stroke(Color.white.opacity(0.35), lineWidth: max(size * 0.015, 1))
                // Glanzlicht oben links
                shape.inset(by: size * 0.07)
                    .fill(LinearGradient(colors: [Color.white.opacity(0.35), .clear], startPoint: .topLeading, endPoint: .center))
                content(color: .white)
            } else {
                shape.fill(Theme.cardRaised)
                shape.inset(by: size * 0.07).fill(Theme.card)
                shape.inset(by: size * 0.07)
                    .stroke(Theme.stroke, lineWidth: max(size * 0.015, 1))
                content(color: Theme.textTertiary)
                if showsProgress && badge.progress > 0 {
                    Circle()
                        .trim(from: 0, to: badge.progress)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: max(size * 0.04, 2), lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(-size * 0.06)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(badge.title), \(badge.isEarned ? "erreicht" : "\(Int(badge.progress * 100)) Prozent")")
    }

    private func content(color: Color) -> some View {
        VStack(spacing: size * 0.02) {
            Image(systemName: badge.symbol)
                .font(.system(size: size * (badge.label == nil ? 0.36 : 0.26), weight: .bold))
            if let label = badge.label {
                Text(label)
                    .font(.system(size: size * 0.17, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, size * 0.14)
            }
        }
        .foregroundStyle(color)
        .shadow(color: .black.opacity(badge.isEarned ? 0.25 : 0), radius: 2, y: 1)
    }

    private var shape: MedalShape { MedalShape(kind: badge.category) }

    private var metalColors: [Color] {
        switch badge.finish {
        case .bronze: [Color(hex: 0xF3C9A0), Color(hex: 0xB8743E), Color(hex: 0x7A4521), Color(hex: 0xD99A66)]
        case .silver: [Color(hex: 0xFFFFFF), Color(hex: 0xB9C0CC), Color(hex: 0x6E7682), Color(hex: 0xDDE2EA)]
        case .gold: [Color(hex: 0xFFF1B8), Color(hex: 0xF7BE45), Color(hex: 0x9C6A0E), Color(hex: 0xFFD97A)]
        case .platinum: [Color(hex: 0xF2FBFF), Color(hex: 0x9FD8F0), Color(hex: 0x4F7E96), Color(hex: 0xD3F1FF)]
        case .special: [Color(hex: 0xF0FFB8), Color(hex: 0xC6FF3D), Color(hex: 0x4F8A00), Color(hex: 0xE2FF8F)]
        }
    }

    private var metal: AngularGradient {
        AngularGradient(colors: metalColors + [metalColors[0]], center: .center, angle: .degrees(-45))
    }

    private var glowColor: Color { metalColors[1] }

    private var face: LinearGradient {
        let colors: [Color]
        switch badge.category {
        case .milestones: colors = [Color(hex: 0x2B2F45), Color(hex: 0x151726)]
        case .streaks: colors = [Color(hex: 0xFF8A3D), Color(hex: 0xC2410C)]
        case .strength: colors = [Color(hex: 0x5B82FF), Color(hex: 0x24379E)]
        case .habits: colors = [Color(hex: 0x8B5CF6), Color(hex: 0x4C1D95)]
        case .nutrition: colors = [Color(hex: 0x22C55E), Color(hex: 0x14532D)]
        case .challenges: colors = [Color(hex: 0x3A3F12), Color(hex: 0x14160A)]
        }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }
}

/// Form je Kategorie: Kreis, Sechseck, Schild, Achteck …
struct MedalShape: InsettableShape {
    var kind: Badge.Category
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        switch kind {
        case .milestones, .nutrition:
            return Path(ellipseIn: r)
        case .streaks:
            return polygon(in: r, sides: 6, rotation: 0)
        case .strength:
            return polygon(in: r, sides: 8, rotation: .pi / 8)
        case .habits:
            return Path(roundedRect: r, cornerRadius: r.width * 0.28, style: .continuous)
        case .challenges:
            return star(in: r)
        }
    }

    func inset(by amount: CGFloat) -> MedalShape {
        var copy = self
        copy.inset += amount
        return copy
    }

    private func polygon(in rect: CGRect, sides: Int, rotation: CGFloat) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        for i in 0..<sides {
            let angle = CGFloat(i) / CGFloat(sides) * 2 * .pi - .pi / 2 + rotation
            let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    /// Weicher 12-zackiger Stern (Rosette) für Monats-Challenges.
    private func star(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.88
        let points = 24
        var path = Path()
        for i in 0..<points {
            let angle = CGFloat(i) / CGFloat(points) * 2 * .pi - .pi / 2
            let radius = i.isMultiple(of: 2) ? outer : inner
            let point = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Konfetti

/// Konfetti-Regen für Erfolge. Läuft einmal durch; bei „Bewegung reduzieren“ nichts.
struct ConfettiView: View {
    var duration: Double = 3.2
    var count = 90
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Piece {
        let x: Double
        let delay: Double
        let speed: Double
        let drift: Double
        let spin: Double
        let size: Double
        let color: Color
        let isCircle: Bool
    }

    private let pieces: [Piece] = {
        var generator = SeededGenerator(seed: 42)
        let colors: [Color] = [Theme.accentFill, Theme.gold, Theme.streak, Theme.protein, Theme.fat, .white]
        return (0..<90).map { _ in
            Piece(
                x: Double.random(in: 0...1, using: &generator),
                delay: Double.random(in: 0...0.6, using: &generator),
                speed: Double.random(in: 0.6...1.2, using: &generator),
                drift: Double.random(in: -60...60, using: &generator),
                spin: Double.random(in: 2...7, using: &generator),
                size: Double.random(in: 6...11, using: &generator),
                color: colors[Int.random(in: 0..<colors.count, using: &generator)],
                isCircle: Bool.random(using: &generator)
            )
        }
    }()

    var body: some View {
        if reduceMotion {
            EmptyView()
        } else {
            TimelineView(.animation) { timeline in
                let elapsed = timeline.date.timeIntervalSince(start)
                Canvas { context, size in
                    guard elapsed < duration + 0.6 else { return }
                    for piece in pieces.prefix(count) {
                        let t = elapsed - piece.delay
                        guard t > 0 else { continue }
                        let y = -20 + t * piece.speed * size.height * 0.55
                        guard y < size.height + 20 else { continue }
                        let x = piece.x * size.width + sin(t * 2 + piece.x * 10) * piece.drift
                        let opacity = max(0, min(1, (duration - t) / 0.8))
                        var copy = context
                        copy.opacity = opacity
                        copy.translateBy(x: x, y: y)
                        copy.rotate(by: .radians(t * piece.spin))
                        let rect = CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)
                        let path = piece.isCircle ? Path(ellipseIn: rect.insetBy(dx: piece.size / 4, dy: 0)) : Path(rect)
                        copy.fill(path, with: .color(piece.color))
                    }
                }
            }
            .allowsHitTesting(false)
            .onAppear { start = Date() }
        }
    }
}

/// Einfacher, reproduzierbarer Zufallsgenerator (gleiches Konfetti bei jedem Start).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 | 1 }
    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

#Preview {
    let earned = Badge(id: "a", title: "100 Trainings", detail: "", symbol: "figure.strengthtraining.traditional", label: "100",
                       category: .milestones, finish: .gold, target: 100, value: 100, earnedAt: .now)
    let streak = Badge(id: "b", title: "8 Wochen", detail: "", symbol: "flame.fill", label: "8",
                       category: .streaks, finish: .silver, target: 8, value: 8, earnedAt: .now)
    let locked = Badge(id: "c", title: "Rekordtag", detail: "", symbol: "bolt.fill", label: "3×",
                       category: .strength, finish: .gold, target: 3, value: 1, earnedAt: nil)
    return HStack(spacing: 20) {
        MedalView(badge: earned)
        MedalView(badge: streak)
        MedalView(badge: locked)
    }
    .padding()
    .background(Theme.background)
    .overlay { ConfettiView() }
}
