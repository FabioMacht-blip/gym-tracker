import SwiftUI

/// Interne Übersicht aller Design-Bausteine (Farben, Schrift, Buttons, Karten, Ringe …).
struct ShowcaseView: View {
    @State private var demoProgress = 0.72
    @State private var streak = 6

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                colors
                bodyMap
                typography
                buttons
                rings
                motivation
                tiles
                RecordCard(exercise: "Bankdrücken", oldValue: "80 kg × 6", newValue: "82,5 kg × 6")
                EmptyStateView(
                    icon: "dumbbell.fill",
                    title: "Noch keine Trainings",
                    message: "Starte dein erstes Training – danach siehst du hier deinen Fortschritt.",
                    actionTitle: "Training starten",
                    action: { Haptics.success() }
                )
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xxl)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Showcase")
    }

    // MARK: Farben

    private var colors: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Farben")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.s), count: 4), spacing: Spacing.s) {
                swatch("Akzent", Theme.accent)
                swatch("Streak", Theme.streak)
                swatch("Gold", Theme.gold)
                swatch("Wasser", Theme.water)
                swatch("Protein", Theme.protein)
                swatch("KH", Theme.carbs)
                swatch("Fett", Theme.fat)
                swatch("Belastet", Theme.recoveryStrained)
            }
        }
        .card()
    }

    private func swatch(_ name: String, _ color: Color) -> some View {
        VStack(spacing: Spacing.xs) {
            RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
                .fill(color)
                .frame(height: 44)
                .shadow(color: color.opacity(0.4), radius: 6)
            Text(name)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    // MARK: Körperkarte

    private var bodyMap: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Körperkarte")
            BodyMapPair(
                intensity: [.chest: 1, .frontDelts: 0.7, .triceps: 0.55, .abs: 0.3, .lats: 0.85, .biceps: 0.45, .quads: 0.25, .glutes: 0.6],
                pulsing: [.hamstrings],
                showsLabels: true
            )
            .frame(height: 260)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.m) {
                    ForEach(MuscleGroup.allCases) { group in
                        MuscleGroupCircle(group: group, isSelected: group == .back)
                    }
                }
                .padding(.vertical, Spacing.xs)
            }
            ExerciseRow(name: "Bankdrücken", primary: [.chest], secondary: [.frontDelts, .triceps], detail: "Brust", trailing: "4 × 6–8")
            ExerciseRow(name: "Kniebeuge", primary: [.quads, .glutes], secondary: [.adductors], detail: "Quadrizeps, Gesäß", trailing: "4 × 5")
            BigStatBars(overline: "Trainings im Monat", value: "12", caption: "Ø 3,5 pro Woche", bars: [2, 3, 4, 3, 4, 2], barLabels: ["KW45", "KW46", "KW47", "KW48", "KW49", "KW50"])
        }
        .card()
    }

    // MARK: Typografie

    private var typography: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionHeader(title: "Typografie")
            Overline(text: "Overline · Heute")
            Text("Bildschirmtitel").font(.screenTitle).foregroundStyle(Theme.textPrimary)
            Text("Kartentitel").font(.cardTitle).foregroundStyle(Theme.textPrimary)
            Text("Fließtext in SF Pro für Beschreibungen und Hinweise.").font(.body).foregroundStyle(Theme.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Text(Fmt.weight(62.5)).font(.number(48)).foregroundStyle(Theme.textPrimary)
                Text("kg").font(.title3.weight(.semibold)).foregroundStyle(Theme.textSecondary)
            }
        }
        .card()
    }

    // MARK: Buttons

    private var buttons: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Buttons")
            Button {
                Haptics.success()
            } label: {
                Label("Training starten", systemImage: "play.fill")
            }
            .buttonStyle(.primary)
            Button("Satz erledigt") { Haptics.setDone() }
                .buttonStyle(.secondary)
            HStack {
                Button("+250 ml") { Haptics.tap() }.buttonStyle(.chip(Theme.water))
                Button("+500 ml") { Haptics.tap() }.buttonStyle(.chip(Theme.water))
                Button("Neuer PR") { Haptics.record() }.buttonStyle(.chip(Theme.gold))
            }
        }
        .card()
    }

    // MARK: Ringe & Balken

    private var rings: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            SectionHeader(title: "Ringe & Balken")
            RingStack(values: [
                RingValue(title: "Kalorien", current: 1980, goal: 2750, unit: "kcal", color: Theme.calories),
                RingValue(title: "Protein", current: 128, goal: 160, unit: "g", color: Theme.protein),
                RingValue(title: "Wasser", current: 1.5, goal: 3, unit: "l", color: Theme.water, digits: 1)
            ])
            MacroBar(title: "Protein", current: 128, goal: 160, color: Theme.protein)
            MacroBar(title: "Kohlenhydrate", current: 210, goal: 330, color: Theme.carbs)
            MacroBar(title: "Fett", current: 52, goal: 80, color: Theme.fat)
            HStack {
                ProgressRing(progress: demoProgress, color: Theme.accent, lineWidth: 10)
                    .frame(width: 64, height: 64)
                Slider(value: $demoProgress, in: 0...1.5)
            }
        }
        .card()
    }

    // MARK: Motivation

    private var motivation: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            SectionHeader(title: "Motivation")
            HStack(spacing: Spacing.xl) {
                StreakFlame(count: streak, size: 28)
                LevelBadge(level: 8, progress: 0.4)
                Spacer()
                Stepper("", value: $streak, in: 0...30)
                    .labelsHidden()
            }
            WeekStrip(days: sampleWeek)
        }
        .card()
    }

    private var sampleWeek: [WeekDay] {
        let days = Calendar.gym.daysOfWeek(containing: AppClock.now)
        let states: [DayState] = [.done, .done, .rest, .planned, .planned, .rest, .rest]
        return zip(days, states).map { WeekDay(date: $0, state: $1, isToday: Calendar.gym.isDate($0, inSameDayAs: AppClock.now)) }
    }

    // MARK: Kacheln

    private var tiles: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Kacheln & Chips")
            HStack(spacing: Spacing.s) {
                StatTile(icon: "heart.fill", title: "Ø-Puls", value: "124", unit: "bpm", tint: Theme.recoveryStrained)
                StatTile(icon: "flame.fill", title: "Kalorien", value: "412", unit: "kcal", tint: Theme.streak)
            }
            FlowLayout {
                MuscleChip(muscle: .chest)
                MuscleChip(muscle: .frontDelts, isPrimary: false)
                MuscleChip(muscle: .triceps, isPrimary: false)
                MuscleChip(muscle: .lats)
            }
        }
        .card()
    }
}

#Preview {
    NavigationStack { ShowcaseView() }
        .preferredColorScheme(.dark)
}
