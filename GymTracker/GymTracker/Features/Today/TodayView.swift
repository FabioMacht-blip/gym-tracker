import SwiftData
import SwiftUI

struct TodayView: View {
    var onOpenTraining: () -> Void = {}
    var onOpenProfile: () -> Void = {}

    @Environment(WorkoutCoordinator.self) private var coordinator
    @State private var showsWizard = false

    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @Query private var profiles: [UserProfile]
    @Query(filter: #Predicate<WorkoutPlan> { $0.isActive }) private var activePlans: [WorkoutPlan]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \MealEntry.date, order: .reverse) private var meals: [MealEntry]
    @Query(sort: \WaterEntry.date, order: .reverse) private var water: [WaterEntry]
    @Query private var xpEvents: [XPEvent]
    @Query(sort: \BodyMeasurement.date, order: .reverse) private var measurements: [BodyMeasurement]
    @Query(sort: \HealthDay.day, order: .reverse) private var healthDays: [HealthDay]
    @State private var route: TodayRoute?
    @State private var showsAddFood = false
    @State private var showsCreatineScanner = false
    @AppStorage(Creatine.doseKey) private var creatineDose = Creatine.defaultDose
    @State private var celebrating: [Badge] = []
    @State private var recap: MonthRecap?
    @AppStorage(BadgeSeenStore.key) private var seenBadges = ""
    @AppStorage(Deload.untilKey) private var deloadUntil: Double = 0
    @AppStorage(Deload.snoozeKey) private var deloadSnooze: Double = 0
    @AppStorage(Deload.lastEndKey) private var deloadLastEnd: Double = 0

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
                ScrollViewReader { proxy in
                VStack(spacing: Spacing.l) {
                    header(model)
                    if let expiry = AppExpiry.expirationDate, AppExpiry.urgency(expiry: expiry, now: AppClock.now) != .fine {
                        ExpiryBanner(expiry: expiry)
                    }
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
                    if let mode = deloadMode {
                        DeloadCard(
                            mode: mode,
                            onStart: {
                                withAnimation(.snappy) {
                                    Deload.start(now: AppClock.now)
                                    deloadUntil = UserDefaults.standard.double(forKey: Deload.untilKey)
                                }
                            },
                            onLater: {
                                withAnimation(.snappy) {
                                    Deload.snooze(now: AppClock.now)
                                    deloadSnooze = UserDefaults.standard.double(forKey: Deload.snoozeKey)
                                }
                            },
                            onStop: {
                                withAnimation(.snappy) {
                                    Deload.stop(now: AppClock.now)
                                    deloadUntil = 0
                                }
                            }
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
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
                    creatineCard
                        .id("creatine")
                    // Apple Health erst zeigen, wenn Daten kommen (Einrichten über Profil).
                    if !healthDays.isEmpty { healthCard }
                    activityCard
                    checkCard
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
                .onAppear {
                    // Screenshot `creatin`: zur Creatin-Karte scrollen.
                    guard UserDefaults.standard.string(forKey: "initialTab") == "creatin" else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        proxy.scrollTo("creatine", anchor: .top)
                    }
                }
                }
            }
            .screenBackground()
            .floatingTabBarInset()
            .toolbar(.hidden, for: .navigationBar)
            .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
            .sheet(isPresented: $showsAddFood) { AddFoodView() }
            .sheet(isPresented: $showsCreatineScanner) { AddFoodView(startsWithScanner: true) }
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
                if AppExpiry.expirationDate != nil, !DemoData.isEnabled {
                    _ = await Reminders.requestPermission()
                    AppExpiry.scheduleReminders()
                }
                Reminders.reschedule(trainingWeekdays: profiles.first?.trainingWeekdays ?? [], streak: snapshot.streak, now: AppClock.now)
                handleScreenshotLaunch(snapshot)
            }
            .fullScreenCover(isPresented: $showsWizard) {
                PlanWizardView(mode: .newPlan) { showsWizard = false }
            }
            .navigationDestination(item: $route) { route in
                switch route {
                case .history: ActivityHistoryView()
                case .check: HealthCheckView()
                case .health: HealthDataView()
                case .plans: PlansView(startsWithNewPlan: true)
                }
            }
        }
    }

    // MARK: Deload

    /// Läuft eine Deload-Woche, oder ist eine sinnvoll? (Im Demo-Modus nur für den Screenshot `deload`.)
    private var deloadMode: DeloadCard.Mode? {
        let now = AppClock.now
        if deloadUntil > now.timeIntervalSince1970 {
            return .active(until: Date(timeIntervalSince1970: deloadUntil))
        }
        if DemoData.isEnabled, UserDefaults.standard.string(forKey: "initialTab") != "deload" { return nil }
        let finished = sessions.filter { $0.endDate != nil && !$0.isDeload }
        let since = deloadLastEnd > 0 ? Date(timeIntervalSince1970: deloadLastEnd) : nil
        let streak = Deload.hardWeekStreak(trainingDates: finished.map(\.startDate), since: since, now: now)
        guard streak >= Deload.weeksWithPlateaus else { return nil }
        var plateaus = 0
        if streak < Deload.weeksForAdvice {
            let histories = ExerciseHistoryEngine.histories(SessionLog.logs(from: finished, now: now))
            plateaus = PlateauDetector.insights(histories, now: now).count
        }
        let snoozed = deloadSnooze > 0 ? Date(timeIntervalSince1970: deloadSnooze) : nil
        return Deload.advice(streak: streak, plateaus: plateaus, now: now, activeUntil: nil, snoozedUntil: snoozed).map { .advice($0) }
    }

    // MARK: Creatin

    private var creatineMeals: [MealEntry] {
        let since = Calendar.gym.date(byAdding: .day, value: -40, to: AppClock.now) ?? AppClock.now
        return meals.filter { $0.date >= since && $0.food?.isCreatine == true }
    }

    private var creatineCard: some View {
        let recent = creatineMeals
        let status = CreatineTracker.status(intakes: recent.map { CreatineIntake(date: $0.date, grams: $0.grams) },
                                            dose: creatineDose, now: AppClock.now)
        return CreatineCard(
            status: status,
            dose: $creatineDose,
            productName: recent.first?.food?.displayName,
            onTake: { takeCreatine(status) },
            onScan: { showsCreatineScanner = true }
        )
    }

    /// Ein Tipp: Rest der Tagesdosis mit dem zuletzt benutzten Creatin-Produkt eintragen.
    private func takeCreatine(_ status: CreatineStatus) {
        let product = creatineMeals.first?.food ?? creatineProduct()
        let grams = status.remaining > 0 ? status.remaining : status.dose
        product.lastUsed = AppClock.now
        let entry = MealEntry(date: AppClock.now, mealType: .suggested(for: AppClock.now), food: product, grams: grams)
        context.insert(entry)
        try? context.save()
        Haptics.success()
        undo?.recordMeal([entry], title: "Creatin", kcal: 0, in: context)
    }

    /// Gescanntes Creatin-Produkt oder ein allgemeines „Creatin Monohydrat“ (0 kcal).
    private func creatineProduct() -> FoodItem {
        let custom = (try? context.fetch(FetchDescriptor<FoodItem>(predicate: #Predicate { $0.isCustom }))) ?? []
        if let scanned = custom.filter(\.isCreatine).max(by: { ($0.lastUsed ?? .distantPast) < ($1.lastUsed ?? .distantPast) }) {
            return scanned
        }
        let item = FoodItem(name: Creatine.genericName, kcal: 0, protein: 0, carbs: 0, fat: 0)
        item.creatineFlag = true
        item.servingGrams = creatineDose
        context.insert(item)
        return item
    }

    // MARK: Apple Health

    private var healthCard: some View {
        let summary = HealthSummary.make(Array(healthDays.prefix(14)), now: AppClock.now)
        return Button {
            Haptics.tap()
            route = .health
        } label: {
            VStack(alignment: .leading, spacing: Spacing.m) {
                HStack {
                    HStack(spacing: Spacing.s) {
                        IllustrationTile(.badgeHealth, size: 32)
                        Text("Apple Health")
                            .font(.sectionTitle)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.textTertiary)
                }
                if let latest = summary.latest {
                    HStack(spacing: 0) {
                        healthStat(latest.steps.map { Fmt.number(Double($0)) }, "Schritte", Theme.accent)
                        healthStat(latest.sleepHours.map(HealthDataView.hours), "Schlaf", Theme.accent2)
                        healthStat(latest.restingHeartRate.map { Fmt.number($0) }, "Ruhepuls", Theme.calories)
                        healthStat(latest.hrv.map { Fmt.number($0) }, "HRV ms", Theme.protein)
                    }
                    if !Calendar.gym.isDate(latest.day, inSameDayAs: AppClock.now) {
                        Text("Stand: \(Fmt.dayMonth(latest.day)) – läuft dein Kurzbefehl?")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                    }
                } else {
                    Text("Schritte, Schlaf, Ruhepuls und HRV automatisch übernehmen – per Kurzbefehl, einmal einrichten.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Label("Jetzt verbinden", systemImage: "link")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .card()
        }
        .buttonStyle(PressScaleStyle())
    }

    private func healthStat(_ value: String?, _ title: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value ?? "–")
                .font(.number(18, weight: .bold))
                .foregroundStyle(value == nil ? Theme.textTertiary : color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Verlauf & Check

    private var activityCard: some View {
        let recent = Array(ActivityLog.items(meals: Array(meals.prefix(40)), water: Array(water.prefix(40)),
                                             sessions: Array(sessions.prefix(10)), measurements: Array(measurements.prefix(10)),
                                             now: AppClock.now).prefix(3))
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Letzte Aktivitäten", actionTitle: "Alle") {
                Haptics.tap()
                route = .history
            }
            if recent.isEmpty {
                Text("Noch nichts eingetragen. Alles, was du isst, trinkst und trainierst, steht hier – und lässt sich zurücksetzen.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                ForEach(recent) { item in
                    HStack(spacing: Spacing.m) {
                        Image(systemName: item.kind.icon)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.onAccent)
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(item.kind == .water ? Theme.water : (item.kind == .workout ? Theme.lavender : Theme.mint)))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text("\(ActivityLog.dayName(item.date, now: AppClock.now).capitalized) · \(ActivityLog.time(item.date))")
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Text(item.amount)
                            .font(.number(15, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                Button {
                    Haptics.tap()
                    route = .history
                } label: {
                    Label("Verlauf & zurücksetzen", systemImage: "clock.arrow.circlepath")
                }
                .buttonStyle(.secondary)
            }
        }
        .card()
    }

    private var checkCard: some View {
        let input = HealthCheckInput.make(profile: profiles.first, measurements: measurements, meals: meals, water: water,
                                          sessions: sessions, healthDays: Array(healthDays.prefix(14)), now: AppClock.now)
        let report = HealthCheck.evaluate(input)
        let hint = report.topHints.first
        let goalsOutdated: Bool = {
            guard let recommended = report.recommendedGoals, let current = input.currentGoals else { return false }
            return HealthCheck.goalsDiffer(current: current, recommended: recommended)
        }()
        return Button {
            Haptics.tap()
            route = .check
        } label: {
            HStack(spacing: Spacing.l) {
                ZStack {
                    ProgressRing(progress: Double(report.score ?? 0) / 100, color: Theme.accentFill, lineWidth: 8)
                    Text(report.score.map { "\($0)" } ?? "–")
                        .font(.number(20, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                }
                .frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Overline(text: "Dein Check")
                    Text(report.scoreVerdict)
                        .font(.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                    Text(goalsOutdated ? "Neue Ziele für dich berechnet – ansehen"
                         : (hint.map { "\($0.title): \($0.verdict)" } ?? (report.missing.isEmpty ? "Alles im grünen Bereich" : "Trag Blutdruck & Maße ein")))
                        .font(.caption)
                        .foregroundStyle(goalsOutdated ? Theme.accent : Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .card()
        }
        .buttonStyle(PressScaleStyle())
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
                    .font(.system(size: 26, weight: .heavy).italic())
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
        if let pick = model.todayPick {
            let day = pick.day
            VStack(alignment: .leading, spacing: Spacing.m) {
                HStack {
                    Overline(text: model.hasTrainedToday ? "Heute erledigt" : (pick.isFlexible ? "Als Nächstes" : "Heutiges Training"),
                             color: Theme.accent)
                        .lineLimit(1)
                    Spacer()
                    Label("\(day.estimatedMinutes) min", systemImage: "clock")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                Text(day.name)
                    .font(.heroTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("\(day.sortedExercises.count) Übungen · \(day.totalSets) Sätze" + (day.plan.map { " · \($0.name)" } ?? ""))
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)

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
            .highlightCard(padding: Spacing.l + 2)
        } else {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Overline(text: "Ruhetag · \(model.dateLine)", color: Theme.water)
                Text("Erholung ist Training")
                    .font(.heroTitle)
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
            .highlightCard(padding: Spacing.l + 2)
        }
    }

    private var runningSession: WorkoutSession? { sessions.first { $0.endDate == nil } }

    private var noPlanCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Overline(text: "Los geht's", color: Theme.accent)
            Text("Dein Trainingsplan")
                .font(.heroTitle)
                .foregroundStyle(Theme.textPrimary)
            Text("Beantworte ein paar Fragen – die App erstellt dir einen Plan, der zu deinem Ziel, deinen Tagen und deiner Ausrüstung passt.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            Button {
                Haptics.tap()
                showsWizard = true
            } label: {
                Label("Plan erstellen lassen", systemImage: "wand.and.stars")
            }
            .buttonStyle(.primary)
            Button {
                Haptics.tap()
                route = .plans
            } label: {
                Label("Eigenen Plan zusammenstellen", systemImage: "list.bullet.clipboard")
            }
            .buttonStyle(.secondary)
        }
        .highlightCard(padding: Spacing.l + 2)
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
        let entry = WaterEntry(date: AppClock.now, milliliters: ml)
        context.insert(entry)
        try? context.save()
        Haptics.success()
        undo?.recordWater(entry, in: context)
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
        case "verlauf":
            route = .history
        case "check":
            route = .check
        case "health":
            route = .health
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

enum TodayRoute: Hashable, Identifiable {
    case history, check, health, plans
    var id: Self { self }
}
