import SwiftData
import SwiftUI

/// Einrichtung beim ersten Start bzw. „Plan neu erstellen“: wenige Fragen → automatischer Plan.
struct PlanWizardView: View {
    enum Mode { case onboarding, newPlan }

    var mode: Mode = .onboarding
    var onFinish: () -> Void

    private enum Step: Int, CaseIterable {
        case welcome, goal, experience, setup, schedule, body, goals, preview
    }

    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]

    @State private var step: Step = .welcome
    @State private var name = ""
    @State private var input = PlanInput()
    @State private var birthDate = Calendar.gym.date(byAdding: .year, value: -25, to: AppClock.now) ?? AppClock.now
    @State private var heightCm: Double = 178
    @State private var weightKg: Double = 75
    @State private var sex: Sex = .unspecified
    @State private var activity: ActivityLevel = .moderate
    @State private var goals: NutritionGoals?
    @State private var includeBody = true
    @State private var didLoad = false
    @State private var movingForward = true

    private var steps: [Step] {
        mode == .onboarding ? Step.allCases.filter { $0 != .goals || includeBody } : [.goal, .experience, .setup, .schedule, .preview]
    }

    private var stepIndex: Int { steps.firstIndex(of: step) ?? 0 }
    private var blueprint: PlanBlueprint { PlanGenerator.generate(input) }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                content
                    .padding(.horizontal, Spacing.screen)
                    .padding(.vertical, Spacing.l)
                    .id(step)
                    .transition(.asymmetric(
                        insertion: .move(edge: movingForward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: movingForward ? .leading : .trailing).combined(with: .opacity)
                    ))
            }
            .scrollDismissesKeyboard(.interactively)
            bottomBar
        }
        .screenBackground()
        .onAppear(perform: load)
    }

    // MARK: Rahmen

    private var topBar: some View {
        VStack(spacing: Spacing.m) {
            HStack {
                if stepIndex > 0 {
                    Button {
                        go(by: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Zurück")
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }
                Spacer()
                Text("Schritt \(stepIndex + 1) von \(steps.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                if mode == .newPlan {
                    Button("Abbrechen") { onFinish() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }
            }
            ProgressBar(progress: Double(stepIndex + 1) / Double(steps.count), color: Theme.accentFill, height: 6)
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.s)
    }

    private var bottomBar: some View {
        Button {
            if step == .preview {
                save()
            } else {
                go(by: 1)
            }
        } label: {
            Label(step == .preview ? "Plan übernehmen" : "Weiter", systemImage: step == .preview ? "checkmark" : "arrow.right")
        }
        .buttonStyle(.primary)
        .disabled(!canContinue)
        .opacity(canContinue ? 1 : 0.5)
        .padding(.horizontal, Spacing.screen)
        .padding(.bottom, Spacing.s)
    }

    private var canContinue: Bool {
        switch step {
        case .schedule: input.weekdays.count >= 2
        default: true
        }
    }

    // MARK: Inhalte

    @ViewBuilder
    private var content: some View {
        switch step {
        case .welcome: welcome
        case .goal: goalStep
        case .experience: experienceStep
        case .setup: setupStep
        case .schedule: scheduleStep
        case .body: bodyStep
        case .goals: goalsStep
        case .preview: previewStep
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            BodyMapPair(intensity: [.chest: 1, .lats: 0.8, .quads: 0.9, .glutes: 0.7, .frontDelts: 0.6, .biceps: 0.5, .abs: 0.4, .hamstrings: 0.6])
                .frame(height: 220)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.m)
            title("Willkommen!", "Ein paar kurze Fragen – dann bekommst du einen Trainingsplan, der zu dir passt. Alles lässt sich später ändern.")
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Wie heißt du?")
                    .font(.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                TextField("Dein Vorname", text: $name)
                    .textInputAutocapitalization(.words)
                    .font(.system(.title3, design: .default, weight: .semibold))
                    .padding(.horizontal, Spacing.m)
                    .frame(height: Metrics.minTap)
                    .background(RoundedRectangle(cornerRadius: Radius.button, style: .continuous).fill(Theme.card))
            }
        }
    }

    private var goalStep: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            title("Was ist dein Ziel?", "Bestimmt Wiederholungen, Pausen und später deine Kalorien.")
            ForEach(FitnessGoal.allCases) { goal in
                optionCard(goal.title, subtitle: goalSubtitle(goal), icon: goal.icon, selected: input.goal == goal) {
                    input.goal = goal
                }
            }
        }
    }

    private func goalSubtitle(_ goal: FitnessGoal) -> String {
        switch goal {
        case .muscleGain: "Mehr Muskeln und Kraft, leichter Kalorienüberschuss"
        case .fatLoss: "Fett verlieren, Muskeln halten, Kaloriendefizit"
        case .recomposition: "Gleichzeitig straffer und stärker werden"
        }
    }

    private var experienceStep: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            title("Wie viel Erfahrung hast du?", "Davon hängt ab, wie viele Sätze du machst.")
            ForEach(Experience.allCases) { level in
                optionCard(level.title, subtitle: level.subtitle, icon: level.icon, selected: input.experience == level) {
                    input.experience = level
                }
            }
        }
    }

    private var setupStep: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            title("Wo trainierst du?", "Die App wählt nur Übungen, die du dort auch machen kannst.")
            ForEach(TrainingSetup.allCases) { setup in
                optionCard(setup.title, subtitle: setup.subtitle, icon: setup.icon, illustration: setup.illustration, selected: input.setup == setup) {
                    input.setup = setup
                }
            }
        }
    }

    private var scheduleStep: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            title("Wann trainierst du?", "Tippe deine Trainingstage an (2–6). Der Plan richtet sich danach.")
            HStack(spacing: Spacing.xs) {
                ForEach(1...7, id: \.self) { weekday in
                    let selected = input.weekdays.contains(weekday)
                    Button {
                        Haptics.selection()
                        withAnimation(.snappy) { toggleWeekday(weekday) }
                    } label: {
                        Text(Weekday.shortName(weekday))
                            .font(.system(.subheadline, design: .default, weight: .bold))
                            .foregroundStyle(selected ? Theme.onAccent : Theme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: Metrics.minTap)
                            .background(Circle().fill(selected ? Theme.accentFill : Theme.card))
                            .overlay(Circle().strokeBorder(selected ? Theme.accentFill : Theme.stroke))
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }
            Text(scheduleHint)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(input.weekdays.count >= 2 ? Theme.accent : Theme.recoveryMid)

            VStack(alignment: .leading, spacing: Spacing.s) {
                Text("Wie lange pro Training?")
                    .font(.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                Picker("Dauer", selection: $input.minutes) {
                    ForEach([30, 45, 60, 75, 90], id: \.self) { minutes in
                        Text("\(minutes) min").tag(minutes)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var scheduleHint: String {
        switch input.weekdays.count {
        case ..<2: "Wähle mindestens 2 Tage."
        case 2: "2 Tage → Ganzkörper"
        case 3: "3 Tage → Ganzkörper A/B/C"
        case 4: "4 Tage → Ober-/Unterkörper"
        case 5: "5 Tage → Push/Pull/Beine + Ober-/Unterkörper"
        case 6: "6 Tage → Push/Pull/Beine 2×"
        default: "Maximal 6 Tage – ein Ruhetag muss sein."
        }
    }

    private func toggleWeekday(_ weekday: Int) {
        if let index = input.weekdays.firstIndex(of: weekday) {
            input.weekdays.remove(at: index)
        } else if input.weekdays.count < 6 {
            input.weekdays.append(weekday)
            input.weekdays.sort()
        }
    }

    private var bodyStep: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            title("Ein paar Körperdaten", "Damit berechnet die App deine Kalorien, Protein und Wasser. Du kannst das auch überspringen.")
            Toggle("Körperdaten angeben", isOn: $includeBody.animation(.snappy))
                .tint(Theme.accentFill)
                .font(.sectionTitle)
                .card()
            if includeBody {
                VStack(spacing: Spacing.m) {
                    DatePicker("Geburtsdatum", selection: $birthDate, in: ...AppClock.now, displayedComponents: [.date])
                        .environment(\.locale, Fmt.locale)
                    Divider()
                    valueStepper("Größe", value: $heightCm, unit: "cm", step: 1, range: 120...230, digits: 0)
                    Divider()
                    valueStepper("Gewicht", value: $weightKg, unit: "kg", step: 0.5, range: 35...250, digits: 1)
                    Divider()
                    Picker("Geschlecht", selection: $sex) {
                        ForEach(Sex.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Divider()
                    HStack {
                        Text("Alltag")
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Picker("Alltag", selection: $activity) {
                            ForEach(ActivityLevel.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.accent)
                    }
                    Text("Alltag ohne Training: Bürojob = kaum aktiv, viel auf den Beinen = sehr aktiv.")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .card()
                .transition(.opacity)
            }
        }
    }

    // MARK: Ziele

    private var age: Int { NutritionGoals.age(birthDate: birthDate, now: AppClock.now) }

    private var recommendedGoals: NutritionGoals {
        NutritionGoals.calculate(weightKg: weightKg, heightCm: heightCm, age: age, sex: sex,
                                 activity: activity, goal: input.goal)
    }

    private func goalBinding(_ keyPath: WritableKeyPath<NutritionGoals, Int>) -> Binding<Int> {
        Binding(
            get: { (goals ?? recommendedGoals)[keyPath: keyPath] },
            set: { newValue in
                var updated = goals ?? recommendedGoals
                updated[keyPath: keyPath] = newValue
                goals = updated
            }
        )
    }

    private var goalsStep: some View {
        let recommended = recommendedGoals
        let current = goals ?? recommended
        var person = ["\(age) Jahre", "\(Fmt.number(heightCm)) cm", "\(Fmt.weight(weightKg)) kg"]
        if sex != .unspecified { person.append(sex.title.lowercased()) }
        person.append("Alltag \(activity.title.lowercased())")
        let bmi = HealthCheck.bmiRating(HealthCheckInput(sex: sex, heightCm: heightCm, weightKg: weightKg))
        return VStack(alignment: .leading, spacing: Spacing.l) {
            title("Deine Tagesziele", "Optimiert für \(person.joined(separator: ", ")) und dein Ziel „\(input.goal.title)“. Du kannst alles anpassen – auch später im Profil oder unter „Dein Check“.")
            if let bmi {
                RatingRow(rating: bmi)
                    .card()
            }
            VStack(spacing: Spacing.m) {
                Stepper("Kalorien: \(current.calories) kcal", value: goalBinding(\.calories), in: 1200...5000, step: 50)
                Divider()
                Stepper("Protein: \(current.protein) g", value: goalBinding(\.protein), in: 40...300, step: 5)
                Divider()
                Stepper("Kohlenhydrate: \(current.carbs) g", value: goalBinding(\.carbs), in: 50...700, step: 10)
                Divider()
                Stepper("Fett: \(current.fat) g", value: goalBinding(\.fat), in: 20...200, step: 5)
                Divider()
                Stepper("Wasser: \(Fmt.liters(fromMilliliters: current.waterMl)) l", value: goalBinding(\.waterMl), in: 1000...6000, step: 250)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.textPrimary)
            .card()
            if current != recommended {
                Button {
                    Haptics.tap()
                    withAnimation(.snappy) { goals = nil }
                } label: {
                    Label("Empfehlung wiederherstellen", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.secondary)
            }
            Text("Kalorien nach Mifflin-St Jeor × Alltag, \(input.goal == .fatLoss ? "−500 kcal" : (input.goal == .muscleGain ? "+300 kcal" : "−150 kcal")) für dein Ziel; Protein \(Fmt.number(Double(recommended.protein) / weightKg, digits: 1)) g pro kg; Wasser 35 ml pro kg.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func valueStepper(_ title: String, value: Binding<Double>, unit: String, step: Double, range: ClosedRange<Double>, digits: Int) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Text("\(Fmt.number(value.wrappedValue, digits: digits)) \(unit)")
                .font(.number(18, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .contentTransition(.numericText(value: value.wrappedValue))
            Stepper(title, value: value.animation(.snappy), in: range, step: step)
                .labelsHidden()
        }
    }

    private var previewStep: some View {
        let plan = blueprint
        return VStack(alignment: .leading, spacing: Spacing.l) {
            title("Dein Plan: \(plan.name)", "\(plan.days.count) Tage pro Woche. Gewichte trägst du beim ersten Training ein – danach schlägt die App die Steigerung vor.")
            ForEach(Array(plan.days.enumerated()), id: \.offset) { _, day in
                VStack(alignment: .leading, spacing: Spacing.s) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Overline(text: day.weekdays.map(Weekday.shortName).joined(separator: " · "), color: Theme.accent)
                            Text(day.name)
                                .font(.cardTitle)
                                .foregroundStyle(Theme.textPrimary)
                        }
                        Spacer()
                        Text("ca. \(PlanGenerator.minutes(of: day.items)) min")
                            .font(.number(14, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    ForEach(day.items, id: \.key) { item in
                        if let definition = ExerciseLibrary.byKey[item.key] {
                            ExerciseRow(
                                name: definition.name,
                                primary: definition.primary,
                                secondary: definition.secondary,
                                detail: definition.primary.map(\.title).joined(separator: ", "),
                                trailing: "\(item.sets) × \(item.repMin)–\(item.repMax)\(definition.timed ? " s" : "")",
                                thumbnailSize: 44
                            )
                        }
                    }
                }
                .card()
            }
        }
    }

    // MARK: Bausteine

    private func title(_ text: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(text)
                .font(.system(size: 30, weight: .heavy).italic())
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func optionCard(_ title: String, subtitle: String, icon: String, illustration: Illustration? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.snappy) { action() }
        } label: {
            HStack(spacing: Spacing.m) {
                if let illustration {
                    IllustrationTile(illustration, size: 52)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(selected ? Theme.onAccent : Theme.accent)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(selected ? Theme.accentFill : Theme.accent.opacity(0.12)))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(.headline, design: .default, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(selected ? Theme.accent : Theme.textTertiary)
            }
            .padding(Spacing.l)
            .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.card))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(selected ? Theme.accentFill : Theme.stroke, lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(PressScaleStyle())
    }

    // MARK: Ablauf

    private func go(by delta: Int) {
        let next = stepIndex + delta
        guard steps.indices.contains(next) else { return }
        movingForward = delta > 0
        Haptics.tap()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { step = steps[next] }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        step = steps[0]
        guard let profile = profiles.first else { return }
        name = profile.name
        input.goal = profile.goal
        input.experience = profile.experience
        input.setup = profile.trainingSetup
        input.minutes = profile.sessionMinutes
        input.weekdays = profile.trainingWeekdays.count >= 2 ? profile.trainingWeekdays : PlanInput.defaultWeekdays(count: profile.weeklyWorkoutGoal)
        if let birth = profile.birthDate { birthDate = birth }
        if let height = profile.heightCm { heightCm = height }
        sex = profile.sex
        activity = profile.activity
    }

    private func save() {
        let profile: UserProfile
        if let existing = profiles.first {
            profile = existing
        } else {
            profile = UserProfile()
            context.insert(profile)
        }
        if mode == .onboarding {
            profile.name = name.trimmingCharacters(in: .whitespaces)
        }
        profile.goal = input.goal
        profile.experience = input.experience
        profile.trainingSetup = input.setup
        profile.sessionMinutes = input.minutes
        profile.trainingWeekdays = input.weekdays.sorted()
        profile.weeklyWorkoutGoal = input.weekdays.count

        if mode == .onboarding, includeBody {
            profile.birthDate = birthDate
            profile.heightCm = heightCm
            profile.sex = sex
            profile.activity = activity
            context.insert(BodyMeasurement(date: AppClock.now, weightKg: weightKg))
            profile.apply(goals ?? recommendedGoals)
        }
        profile.hasCompletedOnboarding = true
        PlanGenerator.materialize(blueprint, in: context)
        Haptics.success()
        onFinish()
    }
}

#Preview {
    PlanWizardView {}
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
