import SwiftUI

// MARK: - Geometrie

/// Eigene, stilisierte Körperfigur in einem 200 × 440-Raster.
/// Formen werden für die linke Bildhälfte definiert und gespiegelt; Formen auf der Mittellinie
/// (Rumpf, Bauch, Trapez, unterer Rücken) werden symmetrisch zusammengesetzt.
enum BodyGeometry {
    static let size = CGSize(width: 200, height: 440)

    enum Outline {
        case smooth([CGPoint])
        case ellipse(CGRect)
    }

    struct Part {
        let outline: Outline
        let mirrored: Bool
    }

    struct Region: Identifiable {
        let id: String
        let muscle: Muscle
        let outline: Outline
        let mirrored: Bool
    }

    // MARK: Hilfen

    private static func pts(_ values: [(CGFloat, CGFloat)]) -> [CGPoint] {
        values.map { CGPoint(x: $0.0, y: $0.1) }
    }

    /// Ergänzt eine linke Hälfte (von oben Mitte nach unten Mitte) zu einer symmetrischen Form.
    private static func symmetric(_ half: [(CGFloat, CGFloat)]) -> [CGPoint] {
        let left = pts(half)
        let right = left.dropFirst().dropLast().reversed().map { CGPoint(x: size.width - $0.x, y: $0.y) }
        return left + right
    }

    /// Glatter, geschlossener Pfad durch alle Punkte (Catmull-Rom → Bézier), skaliert in `rect`.
    static func path(_ outline: Outline, mirrored: Bool, in rect: CGRect) -> Path {
        let sx = rect.width / size.width
        let sy = rect.height / size.height
        func map(_ p: CGPoint) -> CGPoint {
            let x = mirrored ? size.width - p.x : p.x
            return CGPoint(x: rect.minX + x * sx, y: rect.minY + p.y * sy)
        }
        switch outline {
        case .ellipse(let frame):
            let a = map(CGPoint(x: frame.minX, y: frame.minY))
            let b = map(CGPoint(x: frame.maxX, y: frame.maxY))
            return Path(ellipseIn: CGRect(x: min(a.x, b.x), y: a.y, width: abs(b.x - a.x), height: b.y - a.y))
        case .smooth(let raw):
            let p = raw.map(map)
            var path = Path()
            guard p.count > 2 else { return path }
            let n = p.count
            path.move(to: p[0])
            for i in 0..<n {
                let p0 = p[(i - 1 + n) % n], p1 = p[i], p2 = p[(i + 1) % n], p3 = p[(i + 2) % n]
                let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
                let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
                path.addCurve(to: p2, control1: c1, control2: c2)
            }
            path.closeSubpath()
            return path
        }
    }

    // MARK: Grundfigur

    static let baseParts: [Part] = {
        var parts: [Part] = [
            Part(outline: .ellipse(CGRect(x: 82, y: 4, width: 36, height: 44)), mirrored: false),
            Part(outline: .smooth(pts([(90, 40), (110, 40), (112, 66), (88, 66)])), mirrored: false),
            Part(outline: .smooth(symmetric([(100, 56), (86, 58), (70, 63), (59, 72), (57, 100), (62, 130), (66, 168), (70, 198), (66, 222), (78, 232), (100, 236)])), mirrored: false)
        ]
        let limbs: [Outline] = [
            .smooth(pts([(62, 68), (50, 70), (40, 80), (37, 100), (38, 128), (41, 152), (50, 162), (58, 154), (61, 126), (63, 96)])),
            .smooth(pts([(49, 156), (39, 160), (32, 180), (28, 210), (27, 232), (37, 236), (45, 214), (53, 184), (57, 160)])),
            .ellipse(CGRect(x: 23, y: 232, width: 17, height: 30)),
            .smooth(pts([(100, 228), (84, 224), (68, 230), (62, 258), (63, 300), (69, 338), (84, 348), (95, 338), (99, 300)])),
            .smooth(pts([(70, 336), (65, 362), (66, 398), (72, 424), (84, 426), (88, 398), (90, 364), (87, 342)])),
            .ellipse(CGRect(x: 65, y: 419, width: 27, height: 15))
        ]
        for limb in limbs {
            parts.append(Part(outline: limb, mirrored: false))
            parts.append(Part(outline: limb, mirrored: true))
        }
        return parts
    }()

    // MARK: Muskeln

    private static func regions(_ list: [(Muscle, Outline, Bool)]) -> [Region] {
        var result: [Region] = []
        for (index, entry) in list.enumerated() {
            if entry.2 {
                result.append(Region(id: "\(entry.0.rawValue)-\(index)-l", muscle: entry.0, outline: entry.1, mirrored: false))
                result.append(Region(id: "\(entry.0.rawValue)-\(index)-r", muscle: entry.0, outline: entry.1, mirrored: true))
            } else {
                result.append(Region(id: "\(entry.0.rawValue)-\(index)", muscle: entry.0, outline: entry.1, mirrored: false))
            }
        }
        return result
    }

    private static let forearm = Outline.smooth(pts([(47, 160), (38, 166), (33, 186), (30, 214), (31, 228), (38, 226), (45, 206), (51, 180), (53, 164)]))

    static let front: [Region] = regions([
        (.traps, .smooth(pts([(93, 58), (80, 63), (68, 69), (82, 72), (96, 68)])), true),
        (.sideDelts, .smooth(pts([(57, 70), (46, 75), (40, 88), (41, 104), (48, 102), (51, 86)])), true),
        (.frontDelts, .smooth(pts([(68, 70), (58, 74), (52, 86), (53, 102), (61, 100), (67, 86)])), true),
        (.chest, .smooth(pts([(98, 76), (82, 73), (69, 78), (63, 94), (68, 111), (83, 118), (98, 114)])), true),
        (.biceps, .smooth(pts([(52, 106), (44, 111), (41, 128), (43, 148), (50, 155), (56, 143), (58, 122)])), true),
        (.forearms, forearm, true),
        (.abs, .smooth(symmetric([(100, 120), (89, 121), (86, 140), (86, 172), (88, 196), (100, 208)])), false),
        (.obliques, .smooth(pts([(84, 121), (71, 118), (67, 138), (69, 168), (74, 196), (85, 198), (83, 160)])), true),
        (.quads, .smooth(pts([(94, 240), (82, 234), (70, 240), (66, 264), (68, 300), (74, 332), (86, 336), (93, 316), (95, 282)])), true),
        (.adductors, .smooth(pts([(99, 240), (96, 252), (95, 282), (97, 298), (99, 296)])), true),
        (.calves, .smooth(pts([(74, 352), (69, 370), (70, 396), (76, 406), (80, 390), (80, 364)])), true)
    ])

    static let back: [Region] = regions([
        (.sideDelts, .smooth(pts([(55, 70), (45, 76), (39, 90), (41, 104), (46, 96), (49, 82)])), true),
        (.traps, .smooth(symmetric([(100, 48), (93, 54), (82, 63), (68, 70), (80, 78), (91, 96), (100, 126)])), false),
        (.rearDelts, .smooth(pts([(66, 70), (56, 72), (48, 80), (46, 96), (54, 100), (62, 90), (68, 78)])), true),
        (.triceps, .smooth(pts([(52, 104), (43, 110), (40, 130), (42, 150), (50, 156), (56, 142), (58, 118)])), true),
        (.forearms, forearm, true),
        (.lats, .smooth(pts([(88, 98), (78, 82), (64, 86), (61, 108), (66, 138), (78, 160), (92, 150), (96, 124)])), true),
        (.lowerBack, .smooth(symmetric([(100, 150), (92, 154), (82, 166), (80, 190), (84, 206), (100, 210)])), false),
        (.glutes, .smooth(pts([(99, 214), (86, 210), (72, 216), (66, 236), (70, 256), (86, 264), (99, 256)])), true),
        (.hamstrings, .smooth(pts([(96, 270), (84, 268), (70, 272), (66, 296), (70, 326), (82, 338), (92, 330), (97, 302)])), true),
        (.calves, .smooth(pts([(86, 346), (74, 348), (68, 366), (70, 392), (78, 404), (86, 396), (90, 370)])), true)
    ])

    static func regions(for side: BodySide) -> [Region] {
        side == .front ? front : back
    }

    /// Welche Seite zeigt diese Muskeln am besten?
    static func bestSide(for muscles: [Muscle]) -> BodySide {
        let backCount = muscles.filter { !front.map(\.muscle).contains($0) }.count
        return backCount * 2 > muscles.count ? .back : .front
    }
}

// MARK: - Figur

/// Körperfigur (Vorder- oder Rückseite). `intensity` 0…1 pro Muskel steuert das Leuchten.
struct BodyFigure: View {
    var side: BodySide
    var intensity: [Muscle: Double] = [:]
    var tint: Color = Theme.accentFill
    var pulsing: Set<Muscle> = []
    var glow = true
    var onTap: ((Muscle) -> Void)?

    var body: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let lineWidth = max(0.6, geo.size.width / 160)
            ZStack {
                ForEach(BodyGeometry.baseParts.indices, id: \.self) { index in
                    let part = BodyGeometry.baseParts[index]
                    BodyGeometry.path(part.outline, mirrored: part.mirrored, in: rect)
                        .fill(Theme.bodyBase)
                }
                ForEach(BodyGeometry.regions(for: side)) { region in
                    regionView(region, rect: rect, lineWidth: lineWidth)
                }
                if side == .front {
                    absLines(in: rect, lineWidth: lineWidth)
                }
            }
        }
        .aspectRatio(BodyGeometry.size.width / BodyGeometry.size.height, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func regionView(_ region: BodyGeometry.Region, rect: CGRect, lineWidth: CGFloat) -> some View {
        let value = (intensity[region.muscle] ?? 0).clamped(to: 0...1)
        let path = BodyGeometry.path(region.outline, mirrored: region.mirrored, in: rect)
        return ZStack {
            path.fill(Theme.muscleIdle)
            if value > 0 {
                path.fill(
                    LinearGradient(
                        colors: [tint.opacity(0.35 + 0.65 * value), tint.opacity(0.2 + 0.55 * value)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: glow ? tint.opacity(0.7 * value) : .clear, radius: 2 + 6 * value)
            }
            path.stroke(Theme.bodySeam, lineWidth: lineWidth)
        }
        .modifier(PulseModifier(active: pulsing.contains(region.muscle)))
        .contentShape(path)
        .onTapGesture {
            guard let onTap else { return }
            Haptics.tap()
            onTap(region.muscle)
        }
    }

    /// Angedeutete Bauchmuskel-Segmente.
    private func absLines(in rect: CGRect, lineWidth: CGFloat) -> some View {
        let sx = rect.width / BodyGeometry.size.width
        let sy = rect.height / BodyGeometry.size.height
        return Path { path in
            path.move(to: CGPoint(x: 100 * sx, y: 124 * sy))
            path.addLine(to: CGPoint(x: 100 * sx, y: 204 * sy))
            for y in [142.0, 160.0, 179.0] {
                path.move(to: CGPoint(x: 88 * sx, y: y * sy))
                path.addLine(to: CGPoint(x: 112 * sx, y: y * sy))
            }
        }
        .stroke(Theme.bodySeam, lineWidth: lineWidth)
        .allowsHitTesting(false)
    }

    private var accessibilityText: String {
        let active = intensity.filter { $0.value > 0 }.keys.map(\.title).sorted()
        let sideText = side == .front ? "Vorderseite" : "Rückseite"
        return active.isEmpty ? "Körperkarte \(sideText)" : "Körperkarte \(sideText): \(active.joined(separator: ", "))"
    }
}

private struct PulseModifier: ViewModifier {
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder
    func body(content: Content) -> some View {
        if active && !reduceMotion {
            content.phaseAnimator([1.0, 0.55]) { view, phase in
                view.opacity(phase)
            } animation: { _ in
                .easeInOut(duration: 0.9)
            }
        } else {
            content
        }
    }
}

// MARK: - Zusammengesetzte Ansichten

/// Vorder- und Rückseite nebeneinander.
struct BodyMapPair: View {
    var intensity: [Muscle: Double]
    var tint: Color = Theme.accentFill
    var pulsing: Set<Muscle> = []
    var showsLabels = false
    var onTap: ((Muscle) -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.l) {
            figure(.front, label: "Vorne")
            figure(.back, label: "Hinten")
        }
    }

    private func figure(_ side: BodySide, label: String) -> some View {
        VStack(spacing: Spacing.s) {
            BodyFigure(side: side, intensity: intensity, tint: tint, pulsing: pulsing, onTap: onTap)
            if showsLabels {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Ausschnitt der Figur (Oberkörper oder Beine) als Vorschaubild für Übungen und Muskelgruppen.
struct BodyThumbnail: View {
    var primary: [Muscle]
    var secondary: [Muscle] = []
    var side: BodySide?

    private var all: [Muscle] { primary + secondary }
    private var showsLegs: Bool {
        !primary.isEmpty && primary.allSatisfy { !$0.isUpperBody }
    }

    var body: some View {
        GeometryReader { geo in
            let visibleTop: CGFloat = showsLegs ? 205 : 40
            let visibleHeight: CGFloat = showsLegs ? 235 : 215
            let scale = geo.size.height / visibleHeight
            let figureWidth = BodyGeometry.size.width * scale
            let figureHeight = BodyGeometry.size.height * scale
            BodyFigure(
                side: side ?? BodyGeometry.bestSide(for: primary.isEmpty ? all : primary),
                intensity: intensityMap,
                glow: false
            )
            .frame(width: figureWidth, height: figureHeight)
            .offset(x: (geo.size.width - figureWidth) / 2, y: -visibleTop * scale)
        }
        .clipped()
        .allowsHitTesting(false)
    }

    private var intensityMap: [Muscle: Double] {
        var map: [Muscle: Double] = [:]
        for muscle in secondary { map[muscle] = 0.45 }
        for muscle in primary { map[muscle] = 1 }
        return map
    }
}

#Preview {
    BodyMapPair(intensity: [.chest: 1, .frontDelts: 0.5, .triceps: 0.5, .lats: 0.8, .quads: 0.3], showsLabels: true)
        .padding()
        .background(Theme.background)
        .preferredColorScheme(.dark)
}
