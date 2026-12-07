import SwiftData
import SwiftUI

struct TodayView: View {
    var onOpenTraining: () -> Void = {}
    var onOpenProfile: () -> Void = {}

    @Environment(WorkoutCoordinator.self) private var coordinator
    @State private var showsWizard = false

    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query(filter: #Predicate<WorkoutPlan> { $0.isActive }) private var activePlans: [WorkoutPlan]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \MealEntry.date, order: .reverse) private var meals: [MealEntry]
    @Query(sort: \WaterEntry.date, order: .reverse) private var water: [WaterEntry]
    @Query private var xpEvents: [XPEvent]
    @State private var showsAddFood = false
    @State private var celebrating: [Badge] = []
    @State private var recap: MonthRecap?
    @AppStorage(BadgeSeenStore.key) private var seenBadges = ""

    private var snapshot: MotivationSnapshot {
        MotivationSnapshot(now: AppClock.now, sessions: sessions, profile: profiles.first, meals: meals, water: water)
    }

    private func makeModel(_ snapshot: MotivationSnapshot) -> TodayViewModel {
        TodayViewModel(
            now: AppClock.now,
            profile: profiles.first,
            activePlan: activePlans.first,
            sessions: sessions,
            meals: meals,
            water: water,
            xpTotal: xpEvents.reduce(0) { $0 + $1.points } + snapshot.badgeXP,
            weekStreak: snapshot.streak.current
        )
    }

    /// Erreichte, noch nicht gefeierte Abzeichen. Im Demo-Modus gelten nur die zwei neuesten als neu.
    private func unseenBadges(_ snapshot: MotivationSnapshot) -> [Badge] {
        if DemoData.isEnabled { return Array(snapshot.earned.prefix(2)) }
        let seen = Set(seenBadges.split(separator: ",").map(String.init))
        return snapshot.unseen(seen)
    }

    /// In der ersten Monatswoche: Rückblick auf den Vormonat.
    private func pendingRecap(_ snapshot: MotivationSnapshot) -> MonthRecap? {
        let calendar = Calendar.gym
        guard calendar.component(.day, from: AppClock.now) <= 7,
              let previous = calendar.date(byAdding: .month, value: -1, to: AppClock.now) else { return nil }
        return RecapEngine.recap(for: previous, input: snapshot.input)
    }

    private var daysLeftInMonth: Int {
        let calendar = Calendar.gym
        guard let end = calendar.dateInterval(of: .month, for: AppClock.now)?.end else { return 0 }
        return max(calendar.dateComponents([.day], from: calendar.startOfDay(for: AppClock.now), to: end).day ?? 0, 1)
    }

    var body: some View {
        let snapshot = snapshot
        let model = makeModel(snapshot)
        let unseen = unseenBadges(snapshot)
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    header(model)
                    if !unseen.isEmpty {
                        NewBadgeBanner(badges: unseen) {
                            Haptics.tap()
                            celebrating = unseen
                        }
                    }
                    if let pending = pendingRecap(snapshot) {
                        RecapBanner(recap: pending) {
                            Haptics.tap()
                            recap = pending
                        }
                    }
                    if activePlans.isEmpty {
                        noPlanCard
                    } else {
                        heroCard(model)
                    }
                    StreakCard(streak: snapshot.streak, weekDays: model.weekDays)
                    ChallengeCard(challenge: snapshot.challenge, daysLeft: daysLeftInMonth)
                    monthCard(model)
                    ringsCard(model)
                    healthCard
                    if let next = BadgeEngine.closest(snapshot.badges) {
                        NavigationLink {
                            AwardsView(badges: snapshot.badges)
                        } label: {
                            NextBadgeCard(badge: next, earnedCount: snapshot.earned.count, total: snapshot.badges.count)
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.l)
            }
            .screenBackground()
            .floatingTabBarInset()
            .toolbar(.hidden, for: .navigationBar)
            .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
            .sheet(isPresented: $showsAddFood) { AddFoodView() }
            .fullScreenCover(isPresented: Binding(get: { !celebrating.isEmpty }, set: { if !$0 { markCelebrated() } })) {
                BadgeCelebrationView(badges: celebrating)
            }
            .fullScreenCover(item: $recap) { recap in
                RecapView(recap: recap, badges: snapshot.earned.filter { badge in
                    guard let date = badge.earnedAt else { return false }
                    return Calendar.gym.isDate(date, equalTo: recap.monthStart, toGranularity: .month)
                })
            }
            .task {
                Reminders.reschedule(trainingWeekdays: profiles.first?.trainingWeekdays ?? [], streak: snapshot.streak, now: AppClock.now)
                handleScreenshotLaunch(snapshot)
            }
            .fullScreenCover(isPresented: $showsWizard) {
                PlanWizardView(mode: .newPlan) { showsWizard = false }
            }
        }
    }

    // MARK: Kopfzeile

    private func header(_ model: TodayViewModel) -> some View {
        HStack(alignment: .center, spacing: Spacing.m) {
            Button {
                Haptics.tap()
                onOpenProfile()
            } label: {
                AvatarView(name: model.displayName, size: 50)
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Profil öffnen")

            VStack(alignment: .leading, spacing: 1) {
                Text("Willkommen zurück,")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
                Text(model.displayName)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: Spacing.s)
            VStack(alignment: .trailing, spacing: Spacing.s) {
                StreakFlame(count: model.weekStreak, size: 22)
                LevelBadge(level: model.level, progress: model.levelProgress, compact: true)
            }
        }
        .padding(.top, Spacing.s)
    }

    // MARK: Hero

    @ViewBuilder
    private func heroCard(_ model: TodayViewModel) -> some View {
        if let day = model.todayPlanDay {
            VStack(alignment: .leading, spacing: Spacing.m) {
                HStack {
                    Overline(text: model.hasTrainedToday ? "Heute erledigt" : "Heutiges Training", color: Theme.accent)
                        .lineLimit(1)
                    Spacer()
                    Label("\(day.estimatedMinutes) min", systemImage: "clock")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                Text(day.name)
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(day.sortedExercises.count) Übungen · \(day.totalSets) Sätze")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)

                Body3DView(intensity: model.todayMuscleIntensity, selected: nil, autoRotate: true)
                    .frame(height: 300)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.s)

                FlowLayout(spacing: Spacing.xs + 2) {
                    ForEach(day.targetMuscles) { muscle in
                        MuscleChip(muscle: muscle)
                    }
                }

                VStack(spacing: Spacing.s) {
                    ForEach(day.sortedExercises.prefix(3)) { planned in
                        ExerciseRow(planned: planned)
                    }
                    if day.sortedExercises.count > 3 {
                        Text("+ \(day.sortedExercises.count - 3) weitere Übungen")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, Spacing.xs)

                Button {
                    Haptics.success()
                    coordinator.start(day: day, in: context)
                } label: {
                    Label(runningSession != nil ? "Training fortsetzen" : (model.hasTrainedToday ? "Nochmal trainieren" : "Training starten"),
                          systemImage: "play.fill")
                }
                .buttonStyle(.primary)
            }
            .card(padding: Spacing.l + 2, glow: Theme.accent)
        } else {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Overline(text: "Ruhetag · \(model.dateLine)", color: Theme.water)
                Text("Erholung ist Training")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text("Muskeln wachsen in der Pause. Trink genug, iss dein Protein und schlaf gut – morgen geht's weiter.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                Button {
                    if let running = runningSession {
                        coordinator.resume(running)
                    } else {
                        onOpenTraining()
                    }
                } label: {
                    Label(runningSession != nil ? "Training fortsetzen" : "Trotzdem trainieren", systemImage: "dumbbell.fill")
                }
                .buttonStyle(.secondary)
            }
            .card(padding: Spacing.l + 2)
        }
    }

    private var runningSession: WorkoutSession? { sessions.first { $0.endDate == nil } }

    private var noPlanCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Overline(text: "Los geht's", color: Theme.accent)
            Text("Dein Trainingsplan")
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
            Text("Beantworte ein paar Fragen – die App erstellt dir einen Plan, der zu deinem Ziel, deinen Tagen und deiner Ausrüstung passt.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            Button {
                Haptics.tap()
                showsWizard = true
            } label: {
                Label("Plan erstellen", systemImage: "wand.and.stars")
            }
            .buttonStyle(.primary)
        }
        .card(padding: Spacing.l + 2, glow: Theme.accent)
    }

    // MARK: Monat

    private func monthCard(_ model: TodayViewModel) -> some View {
        let average = model.averagePerWeek()
        return BigStatBars(
            overline: "Trainings im \(model.monthName)",
            value: "\(model.workoutsThisMonth)",
            caption: average > 0 ? "Ø \(Fmt.number(average, digits: 1)) pro Woche" : "Leg los – jede Einheit zählt",
            bars: model.weeklyWorkoutCounts().map(Double.init),
            barLabels: model.weekNumbers().map { "KW\($0)" }
        )
        .card()
    }

    // MARK: Ringe

    private func ringsCard(_ model: TodayViewModel) -> some View {
        let profile = profiles.first
        return VStack(alignment: .leading, spacing: Spacing.l) {
            SectionHeader(title: "Ernährung heute", actionTitle: "Eintragen") { showsAddFood = true }
            RingStack(values: [
                RingValue(title: "Kalorien", current: model.caloriesToday, goal: Double(profile?.calorieGoal ?? 2600), unit: "kcal", color: Theme.calories),
                RingValue(title: "Protein", current: model.proteinToday, goal: Double(profile?.proteinGoal ?? 150), unit: "g", color: Theme.protein),
                RingValue(title: "Wasser", current: Double(model.waterTodayMl) / 1000, goal: Double(profile?.waterGoalMl ?? 3000) / 1000, unit: "l", color: Theme.water, digits: 1)
            ])
            HStack(spacing: Spacing.s) {
                Image(systemName: "drop.fill")
                    .foregroundStyle(Theme.water)
                Text("Wasser")
                    .font(.label)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Button("+250 ml") { addWater(250) }
                    .buttonStyle(.chip(Theme.water))
                Button("+500 ml") { addWater(500) }
                    .buttonStyle(.chip(Theme.water))
            }
        }
        .card()
    }

    private func addWater(_ ml: Int) {
        context.insert(WaterEntry(date: AppClock.now, milliliters: ml))
        try? context.save()
        Haptics.success()
    }

    // MARK: Health

    private var healthCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Watch & Health")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)], spacing: Spacing.s) {
                StatTile(icon: "figure.walk", title: "Schritte", value: "–", tint: Theme.accent)
                StatTile(icon: "bed.double.fill", title: "Schlaf letzte Nacht", value: "–", tint: Theme.protein)
                StatTile(icon: "heart.fill", title: "Ruhepuls", value: "–", unit: "bpm", tint: Theme.recoveryStrained)
                StatTile(icon: "waveform.path.ecg", title: "HRV", value: "–", unit: "ms", tint: Theme.fat)
            }
            Label("Die Werte kommen bald automatisch aus Apple Health (per Kurzbefehl).", systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .card()
    }

    // MARK: Abzeichen

    private func markCelebrated() {
        BadgeSeenStore.markSeen(celebrating.map(\.id))
        seenBadges = UserDefaults.standard.string(forKey: BadgeSeenStore.key) ?? seenBadges
        celebrating = []
    }

    /// Screenshot-Modi `abzeichen` (Feier) und `rueckblick` (Monatsrückblick).
    private func handleScreenshotLaunch(_ snapshot: MotivationSnapshot) {
        switch UserDefaults.standard.string(forKey: "initialTab") {
        case "abzeichen":
            celebrating = Array(snapshot.earned.prefix(1))
        case "rueckblick":
            if let previous = Calendar.gym.date(byAdding: .month, value: -1, to: AppClock.now) {
                recap = RecapEngine.recap(for: previous, input: snapshot.input)
            }
        default:
            break
        }
    }
}

#Preview {
    TodayView()
        .environment(WorkoutCoordinator())
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
