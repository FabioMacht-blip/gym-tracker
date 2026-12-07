import SwiftUI

/// Farbverläufe für die Rückblick-Seiten.
enum RecapPalette {
    static let gradients: [[Color]] = [
        [Color(hex: 0xC6FF3D), Color(hex: 0x2F7D00)],
        [Color(hex: 0xFF8A3D), Color(hex: 0xB8202C)],
        [Color(hex: 0x5B82FF), Color(hex: 0x2A1B7A)],
        [Color(hex: 0xFF5FA2), Color(hex: 0x6B1FA8)],
        [Color(hex: 0x3FD4FF), Color(hex: 0x0D4F7A)],
        [Color(hex: 0xFFD23F), Color(hex: 0xC2410C)]
    ]

    static func gradient(_ index: Int) -> LinearGradient {
        let colors = gradients[index % gradients.count]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Monatsrückblick als Story (wie „Wrapped“): Seiten laufen automatisch, Tippen links/rechts blättert.
struct RecapView: View {
    let recap: MonthRecap
    var badges: [Badge] = []

    @State private var page = 0
    @State private var progress: Double = 0
    @State private var shareImage: Image?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let pageDuration: Double = 5

    private var pages: [RecapPage] {
        var result: [RecapPage] = [
            RecapPage(overline: "Dein Rückblick", value: recap.monthName, caption: "Bereit für deine Zahlen?", symbol: "sparkles"),
            RecapPage(overline: "Trainings", value: "\(recap.workouts)",
                      caption: recap.comparisonText ?? "An \(recap.activeDays) Tagen warst du aktiv.", symbol: "figure.strengthtraining.traditional"),
            RecapPage(overline: "Zeit im Training", value: hoursText,
                      caption: "Das sind \(Fmt.number(recap.minutes / Double(max(recap.workouts, 1)))) Minuten pro Einheit.", symbol: "stopwatch.fill"),
            RecapPage(overline: "Bewegtes Gewicht", value: Fmt.volume(recap.volume),
                      caption: VolumeComparison.text(for: recap.volume) ?? "\(recap.sets) Sätze insgesamt.", symbol: "scalemass.fill")
        ]
        if let favorite = recap.favoriteExercise {
            result.append(RecapPage(overline: "Deine Lieblingsübung", value: favorite.name,
                                    caption: "\(favorite.sets) Sätze in einem Monat.", symbol: "heart.fill", smallValue: true))
        }
        if let muscle = recap.topMuscle {
            result.append(RecapPage(overline: "Am meisten trainiert", value: muscle.title,
                                    caption: weekdayText ?? "Dein stärkster Fokus.", symbol: "figure.arms.open", smallValue: true, muscle: muscle))
        }
        if recap.records > 0 {
            result.append(RecapPage(overline: "Persönliche Rekorde", value: "\(recap.records)",
                                    caption: recap.records == 1 ? "Ein neuer Bestwert – weiter so!" : "So viele Bestwerte in einem Monat!", symbol: "trophy.fill"))
        }
        if !badges.isEmpty {
            result.append(RecapPage(overline: "Neue Abzeichen", value: "\(badges.count)",
                                    caption: badges.prefix(3).map(\.title).joined(separator: " · "), symbol: "medal.fill", badges: Array(badges.prefix(4))))
        }
        result.append(RecapPage(overline: "Das war dein \(recap.monthName)", value: "", caption: "", symbol: "checkmark.seal.fill", isSummary: true))
        return result
    }

    private var hoursText: String {
        let hours = recap.minutes / 60
        return hours >= 1 ? "\(Fmt.number(hours, digits: 1)) h" : "\(Fmt.number(recap.minutes)) min"
    }

    private var weekdayText: String? {
        guard let weekday = recap.favoriteWeekday else { return nil }
        let names = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
        return "Dein Trainingstag: \(names[(weekday - 1).clamped(to: 0...6)])."
    }

    var body: some View {
        let pages = pages
        let current = pages[min(page, pages.count - 1)]
        ZStack {
            RecapPalette.gradient(page).ignoresSafeArea()
                .animation(.easeInOut(duration: 0.4), value: page)

            if current.isSummary {
                summary
            } else {
                pageContent(current)
                    .id(page)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            }

            // Tippzonen
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture { go(to: page - 1, count: pages.count) }
                Color.clear.contentShape(Rectangle()).onTapGesture { go(to: page + 1, count: pages.count) }
            }
            .padding(.top, 90)
            .padding(.bottom, current.isSummary ? 160 : 0)

            VStack {
                progressBars(count: pages.count)
                Spacer()
            }
        }
        .foregroundStyle(.white)
        .statusBarHidden()
        .task(id: page) {
            progress = 0
            guard page < pages.count - 1 else { progress = 1; return }
            withAnimation(.linear(duration: Self.pageDuration)) { progress = 1 }
            try? await Task.sleep(for: .seconds(Self.pageDuration))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) { page = min(page + 1, pages.count - 1) }
        }
        .onAppear { renderShareImage() }
    }

    private func go(to target: Int, count: Int) {
        guard target >= 0 else { return }
        guard target < count else { dismiss(); return }
        Haptics.selection()
        withAnimation(.snappy) { page = target }
    }

    private func progressBars(count: Int) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                GeometryReader { geo in
                    Capsule().fill(.white.opacity(0.3))
                        .overlay(alignment: .leading) {
                            Capsule().fill(.white)
                                .frame(width: geo.size.width * (index < page ? 1 : index == page ? progress : 0))
                        }
                }
                .frame(height: 3)
            }
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.bold))
                    .frame(width: 40, height: 40)
            }
            .accessibilityLabel("Schließen")
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.s)
    }

    private func pageContent(_ item: RecapPage) -> some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Spacer()
            Image(systemName: item.symbol)
                .font(.system(size: 44, weight: .bold))
                .opacity(0.9)
            Text(item.overline.uppercased())
                .font(.system(.headline, design: .rounded, weight: .heavy))
                .tracking(1.5)
                .opacity(0.85)
            Text(item.value)
                .font(.system(size: item.smallValue ? 46 : 84, weight: .heavy, design: .rounded))
                .lineLimit(2)
                .minimumScaleFactor(0.4)
            Text(item.caption)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .opacity(0.9)
                .fixedSize(horizontal: false, vertical: true)
            if let muscle = item.muscle {
                BodyMapPair(intensity: [muscle: 1], tint: .white)
                    .frame(height: 200)
                    .padding(.top, Spacing.s)
            }
            if !item.badges.isEmpty {
                HStack(spacing: Spacing.m) {
                    ForEach(item.badges) { badge in
                        MedalView(badge: badge, size: 70)
                    }
                }
            }
            Spacer()
            Spacer()
        }
        .padding(.horizontal, Spacing.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summary: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            RecapShareCard(recap: recap)
                .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
                .padding(.horizontal, Spacing.xl)
            if let shareImage {
                ShareLink(item: shareImage, preview: SharePreview("Mein \(recap.monthName)", image: shareImage)) {
                    Label("Teilen", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity, minHeight: Metrics.minTap)
                        .background(Capsule().fill(.white))
                }
                .padding(.horizontal, Spacing.xl)
            }
            Button("Fertig") { dismiss() }
                .font(.headline)
                .foregroundStyle(.white)
                .frame(minHeight: 44)
            Spacer()
        }
    }

    @MainActor
    private func renderShareImage() {
        let renderer = ImageRenderer(content: RecapShareCard(recap: recap).frame(width: 360))
        renderer.scale = 3
        if let image = renderer.uiImage {
            shareImage = Image(uiImage: image)
        }
    }
}

private struct RecapPage {
    var overline: String
    var value: String
    var caption: String
    var symbol: String
    var smallValue = false
    var muscle: Muscle?
    var badges: [Badge] = []
    var isSummary = false
}

/// Teilbare Karte mit den wichtigsten Zahlen des Monats.
struct RecapShareCard: View {
    let recap: MonthRecap

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MEIN MONAT")
                        .font(.system(.caption, design: .rounded, weight: .heavy))
                        .tracking(1.5)
                        .foregroundStyle(Theme.onAccent.opacity(0.7))
                    Text(recap.monthYear)
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.onAccent)
                }
                Spacer()
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
            }
            Grid(horizontalSpacing: Spacing.m, verticalSpacing: Spacing.m) {
                GridRow {
                    stat("\(recap.workouts)", "Trainings")
                    stat(Fmt.volume(recap.volume), "Volumen")
                }
                GridRow {
                    stat("\(Fmt.number(recap.minutes / 60, digits: 1)) h", "Trainingszeit")
                    stat("\(recap.records)", "Rekorde")
                }
            }
            if let favorite = recap.favoriteExercise {
                Label("Lieblingsübung: \(favorite.name)", systemImage: "heart.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.onAccent)
            }
            Text("Gym Tracker")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.onAccent.opacity(0.6))
        }
        .padding(Spacing.xl)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(RecapPalette.gradient(0)))
    }

    private func stat(_ value: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.onAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.onAccent.opacity(0.7))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white.opacity(0.25)))
    }
}
