import SwiftUI

// MARK: - Serie

/// Wochen-Serie mit Flamme, Jokern und Wochenleiste. Tippen öffnet die Details.
struct StreakCard: View {
    let streak: StreakStatus
    let weekDays: [WeekDay]
    @State private var showsDetail = false

    var body: some View {
        Button {
            Haptics.tap()
            showsDetail = true
        } label: {
            VStack(alignment: .leading, spacing: Spacing.l) {
                HStack(alignment: .center, spacing: Spacing.m) {
                    StreakFlame(count: streak.current, size: 30, showsCount: false)
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Overline(text: "Serie", color: Theme.streak)
                        Text(streak.headline)
                            .font(.system(.title3, design: .rounded, weight: .heavy))
                            .foregroundStyle(Theme.textPrimary)
                    }
                    Spacer()
                    JokerRow(count: streak.jokers)
                }
                Text(streak.detail)
                    .font(.subheadline)
                    .foregroundStyle(streak.isAtRisk ? Theme.streak : Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                WeekStrip(days: weekDays)
                    .padding(.bottom, Spacing.xs)
            }
            .card(glow: streak.isAtRisk ? Theme.streak : nil)
        }
        .buttonStyle(PressScaleStyle())
        .sheet(isPresented: $showsDetail) {
            StreakDetailView(streak: streak)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

/// Joker als kleine Schilde (max. 2).
struct JokerRow: View {
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<StreakStatus.maxJokers, id: \.self) { index in
                Image(systemName: index < count ? "shield.lefthalf.filled" : "shield")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(index < count ? AnyShapeStyle(Theme.goldGradient) : AnyShapeStyle(Theme.textTertiary))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) Joker")
    }
}

struct StreakDetailView: View {
    let streak: StreakStatus

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                StreakFlame(count: streak.current, size: 54)
                    .padding(.top, Spacing.xl)
                Text(streak.headline)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                HStack(spacing: Spacing.s) {
                    StatTile(icon: "flame.fill", title: "Aktuell", value: "\(streak.current)", unit: "Wo.", tint: Theme.streak)
                    StatTile(icon: "crown.fill", title: "Rekord", value: "\(streak.best)", unit: "Wo.", tint: Theme.gold)
                    StatTile(icon: "shield.lefthalf.filled", title: "Joker", value: "\(streak.jokers)", tint: Theme.accent)
                }

                VStack(alignment: .leading, spacing: Spacing.m) {
                    SectionHeader(title: "Letzte 16 Wochen")
                    let weeks = Array(streak.weeks.suffix(16))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 6) {
                        ForEach(weeks) { week in
                            weekCell(week)
                        }
                    }
                    HStack(spacing: Spacing.m) {
                        legend(color: Theme.accentFill, text: "Ziel erreicht")
                        legend(color: Theme.gold, text: "Joker")
                        legend(color: Theme.cardRaised, text: "Verpasst")
                    }
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
                }
                .card()

                VStack(alignment: .leading, spacing: Spacing.s) {
                    SectionHeader(title: "So funktioniert's")
                    rule("flame.fill", "Jede Woche mit \(streak.goal) Trainings verlängert deine Serie.")
                    rule("shield.lefthalf.filled", "Alle \(StreakStatus.weeksPerJoker) Wochen am Stück bekommst du einen Joker (max. \(StreakStatus.maxJokers)).")
                    rule("heart.fill", "Verpasst du eine Woche, rettet ein Joker automatisch deine Serie – krank sein oder Urlaub ist okay.")
                    rule("target", "Dein Wochenziel änderst du im Profil.")
                }
                .card()
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
    }

    private func weekCell(_ week: StreakWeek) -> some View {
        let color: Color
        switch week.state {
        case .achieved: color = Theme.accentFill
        case .joker: color = Theme.gold
        case .missed: color = Theme.cardRaised
        case .current: color = week.achievedAt != nil ? Theme.accentFill : Theme.accent.opacity(0.25)
        }
        return RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(color)
            .frame(height: 26)
            .overlay {
                Text("\(week.workouts)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(week.state == .missed ? Theme.textTertiary : Theme.onAccent)
            }
            .overlay {
                if week.state == .current {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.accent, lineWidth: 1.5)
                }
            }
    }

    private func legend(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(text)
        }
    }

    private func rule(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).font(.subheadline).foregroundStyle(Theme.textSecondary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.streak)
        }
    }
}

// MARK: - Monats-Challenge

struct ChallengeCard: View {
    let challenge: MonthlyChallenge
    var daysLeft: Int

    var body: some View {
        HStack(spacing: Spacing.l) {
            ZStack {
                Circle().stroke(Theme.accent.opacity(0.15), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: challenge.fraction)
                    .stroke(
                        AngularGradient(colors: [Theme.accentFill.opacity(0.6), Theme.accentFill], center: .center),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: Theme.accentFill.opacity(0.4), radius: 6)
                Image(systemName: challenge.isCompleted ? "checkmark" : challenge.symbol)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 84, height: 84)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Overline(text: challenge.title, color: Theme.accent)
                Text(challenge.isCompleted ? "Geschafft! Die Medaille gehört dir." : challenge.goalText)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(challenge.progressText)
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                if !challenge.isCompleted {
                    Text(daysLeft == 1 ? "Noch 1 Tag" : "Noch \(daysLeft) Tage")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .card(glow: challenge.isCompleted ? Theme.accent : nil)
    }
}

// MARK: - Abzeichen

/// „Fast geschafft“: das nächste Abzeichen mit Fortschritt.
struct NextBadgeCard: View {
    let badge: Badge
    var earnedCount: Int
    var total: Int

    var body: some View {
        HStack(spacing: Spacing.m) {
            MedalView(badge: badge, size: 58)
            VStack(alignment: .leading, spacing: 3) {
                Overline(text: "Fast geschafft", color: Theme.gold)
                Text(badge.title)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                Text(badge.detail)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
                ProgressBar(progress: badge.progress, color: Theme.gold, height: 5)
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                Text("\(earnedCount)")
                    .font(.number(20, weight: .heavy))
                    .foregroundStyle(Theme.textPrimary)
                Text("von \(total)")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .card()
    }
}

/// Neues Abzeichen zum Feiern (oben in „Heute“).
struct NewBadgeBanner: View {
    let badges: [Badge]
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Spacing.m) {
                ZStack {
                    ForEach(Array(badges.prefix(3).enumerated()), id: \.element.id) { index, badge in
                        MedalView(badge: badge, size: 52)
                            .offset(x: CGFloat(index) * 14)
                            .zIndex(Double(-index))
                    }
                }
                .frame(width: 52 + CGFloat(min(badges.count, 3) - 1) * 14, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Overline(text: badges.count == 1 ? "Neues Abzeichen!" : "\(badges.count) neue Abzeichen!", color: Theme.gold)
                    Text(badges.first?.title ?? "")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("+\(badges.count * Badge.xp) XP · Tippen zum Ansehen")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .card(glow: Theme.gold)
        }
        .buttonStyle(PressScaleStyle())
    }
}

// MARK: - Trends

struct TrendsCard: View {
    let trends: [Trend]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Trends")
            if trends.isEmpty {
                Text("Nach 4 Wochen Training siehst du hier, ob du dich verbesserst (90 Tage im Vergleich zum Jahr).")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                Text("Letzte 90 Tage im Vergleich zu 365 Tagen")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                ForEach(trends) { trend in
                    HStack(spacing: Spacing.m) {
                        Image(systemName: trend.isUp ? "arrow.up" : "arrow.down")
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(trend.isUp ? Theme.onAccent : Theme.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(trend.isUp ? Theme.accentFill : Theme.recoveryMid))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(trend.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text("Jahr: \(trend.baselineText)")
                                .font(.caption)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        Spacer()
                        Text(trend.recentText)
                            .font(.number(17, weight: .bold))
                            .foregroundStyle(trend.isUp ? Theme.accent : Theme.recoveryMid)
                    }
                }
            }
        }
        .card()
    }
}

// MARK: - Rückblick

struct RecapBanner: View {
    let recap: MonthRecap
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Spacing.m) {
                Image(systemName: "sparkles")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(RecapPalette.gradient(0)))
                VStack(alignment: .leading, spacing: 2) {
                    Overline(text: "Dein Rückblick ist da", color: Theme.accent)
                    Text("\(recap.monthName) in Zahlen")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(recap.workouts) Trainings · \(Fmt.volume(recap.volume))")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.accent)
            }
            .card(glow: Theme.accent)
        }
        .buttonStyle(PressScaleStyle())
    }
}
