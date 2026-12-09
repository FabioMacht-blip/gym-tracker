import SwiftUI

/// Alle Abzeichen nach Kategorie – erreichte glänzen, offene zeigen ihren Fortschritt.
struct AwardsView: View {
    let badges: [Badge]
    @State private var selected: Badge?

    private var earnedCount: Int { badges.filter(\.isEarned).count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                header
                ForEach(Badge.Category.allCases) { category in
                    let items = badges.filter { $0.category == category }
                    if !items.isEmpty {
                        section(category, items: items)
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Abzeichen")
        .sheet(item: $selected) { badge in
            BadgeDetailView(badge: badge)
                .presentationDetents([.large])
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(earnedCount) von \(badges.count)")
                    .font(.number(30, weight: .heavy))
                    .foregroundStyle(Theme.textPrimary)
                Text("Abzeichen gesammelt · je +\(Badge.xp) XP")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            ProgressRingSmall(progress: badges.isEmpty ? 0 : Double(earnedCount) / Double(badges.count))
        }
        .card()
    }

    private func section(_ category: Badge.Category, items: [Badge]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.s) {
                IllustrationTile(category.illustration, size: 36)
                SectionHeader(title: category.title)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.m), count: 3), spacing: Spacing.l) {
                ForEach(items) { badge in
                    Button {
                        Haptics.tap()
                        selected = badge
                    } label: {
                        VStack(spacing: Spacing.s) {
                            MedalView(badge: badge, size: 84)
                            Text(badge.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(badge.isEarned ? Theme.textPrimary : Theme.textSecondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                            Text(badge.earnedAt.map { Fmt.dayMonth($0) } ?? "\(Int(badge.progress * 100)) %")
                                .font(.caption2)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }
        }
    }
}

private struct ProgressRingSmall: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(Theme.gold.opacity(0.18), lineWidth: 7)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "medal.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.goldGradient)
        }
        .frame(width: 58, height: 58)
    }
}

/// Große Medaille zum Drehen (wie bei den Apple-Watch-Auszeichnungen) mit Beschreibung.
struct BadgeDetailView: View {
    let badge: Badge
    var celebrates = false
    @State private var angle: Double = 0
    @State private var dragStart: Double = 0
    @State private var appeared = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            RadialGradient(colors: [(badge.isEarned ? Theme.gold : Theme.textTertiary).opacity(0.18), .clear],
                           center: .center, startRadius: 10, endRadius: 260)
                .ignoresSafeArea()

            VStack(spacing: Spacing.l) {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.bold))
                            .frame(width: 40, height: 40)
                            .background(Theme.card, in: Circle())
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .accessibilityLabel("Schließen")
                }
                Spacer()
                MedalView(badge: badge, size: 210, showsProgress: false)
                    .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                    .scaleEffect(appeared ? 1 : 0.6)
                    .opacity(appeared ? 1 : 0)
                    .gesture(
                        DragGesture()
                            .onChanged { value in angle = dragStart + value.translation.width * 0.8 }
                            .onEnded { value in
                                let velocity = value.predictedEndTranslation.width - value.translation.width
                                let target = ((dragStart + value.translation.width * 0.8 + velocity * 0.6) / 360).rounded() * 360
                                withAnimation(.spring(response: 0.8, dampingFraction: 0.7)) { angle = target }
                                dragStart = target
                            }
                    )
                VStack(spacing: Spacing.s) {
                    Text(badge.title)
                        .font(.system(size: 30, weight: .heavy).italic())
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(badge.detail)
                        .font(.body)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                    if let date = badge.earnedAt {
                        Label("Erreicht am \(Fmt.dayMonth(date)) \(date.formatted(.dateTime.year().locale(Fmt.locale)))", systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.gold)
                            .padding(.top, Spacing.xs)
                    } else {
                        VStack(spacing: Spacing.xs) {
                            ProgressBar(progress: badge.progress, color: Theme.accent, height: 8)
                                .frame(maxWidth: 240)
                            Text("\(Int(badge.progress * 100)) % geschafft")
                                .font(.caption)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .padding(.top, Spacing.xs)
                    }
                }
                .padding(.horizontal, Spacing.xl)
                Spacer()
                Text("Zum Drehen ziehen")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(Spacing.screen)

            if celebrates && badge.isEarned {
                ConfettiView().ignoresSafeArea()
            }
        }
        .onAppear {
            if celebrates && badge.isEarned { Haptics.record() }
            withAnimation(reduceMotion ? nil : Animation.spring(response: 0.6, dampingFraction: 0.65)) { appeared = true }
            if celebrates && badge.isEarned && !reduceMotion {
                withAnimation(.easeOut(duration: 1.4).delay(0.2)) { angle = 360 }
                dragStart = 360
            }
        }
    }
}

/// Mehrere neue Abzeichen nacheinander feiern.
struct BadgeCelebrationView: View {
    let badges: [Badge]
    @State private var index = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        TabView(selection: $index) {
            ForEach(Array(badges.enumerated()), id: \.element.id) { offset, badge in
                BadgeDetailView(badge: badge, celebrates: true)
                    .tag(offset)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: badges.count > 1 ? .always : .never))
        .background(Theme.background)
        .ignoresSafeArea()
    }
}

#Preview {
    NavigationStack {
        AwardsView(badges: MotivationSnapshot(input: MotivationInput(now: .now, records: [], weeklyGoal: 4)).badges)
    }
}
