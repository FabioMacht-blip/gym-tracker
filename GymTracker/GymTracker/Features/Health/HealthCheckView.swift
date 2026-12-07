import SwiftData
import SwiftUI

/// „Dein Check“: bewertet Körper, Herz, Ernährung und Training mit allgemeinen Richtwerten
/// und schlägt Tagesziele vor, die zu Alter, Größe, Gewicht und Ziel passen.
struct HealthCheckView: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query(sort: \BodyMeasurement.date, order: .reverse) private var measurements: [BodyMeasurement]
    @Query(sort: \MealEntry.date, order: .reverse) private var meals: [MealEntry]
    @Query(sort: \WaterEntry.date, order: .reverse) private var water: [WaterEntry]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \HealthDay.day, order: .reverse) private var healthDays: [HealthDay]

    @State private var showsMeasurement = false
    @State private var showsGoalEditor = false
    @State private var applied = false

    private var input: HealthCheckInput {
        HealthCheckInput.make(profile: profiles.first, measurements: measurements, meals: meals, water: water,
                              sessions: sessions, healthDays: Array(healthDays.prefix(14)), now: AppClock.now)
    }

    var body: some View {
        let input = input
        let report = HealthCheck.evaluate(input)
        ScrollView {
            VStack(spacing: Spacing.l) {
                scoreCard(report)
                if let recommended = report.recommendedGoals, let current = input.currentGoals {
                    goalsCard(recommended: recommended, current: current, input: input)
                }
                if !report.missing.isEmpty {
                    missingCard(report.missing)
                }
                ForEach(HealthCategory.allCases) { category in
                    let items = report.items(in: category)
                    if !items.isEmpty {
                        categoryCard(category, items: items)
                    }
                }
                Text("Allgemeine Richtwerte (WHO, ESC/ESH, Deutsche Hochdruckliga, ACE) zur Orientierung – kein Ersatz für eine ärztliche Untersuchung.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Spacing.xs)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Dein Check")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showsMeasurement = true
                } label: {
                    Image(systemName: "plus")
                        .font(.body.weight(.semibold))
                }
                .accessibilityLabel("Werte eintragen")
            }
        }
        .sheet(isPresented: $showsMeasurement) {
            NavigationStack {
                MeasurementEditorView(lastWeight: input.weightKg)
            }
        }
        .sheet(isPresented: $showsGoalEditor) {
            if let profile = profiles.first {
                NavigationStack { GoalsEditorView(profile: profile) }
                    .presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: Karten

    private func scoreCard(_ report: HealthReport) -> some View {
        HStack(spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Overline(text: "Dein Gesundheits-Check")
                Text(report.scoreVerdict)
                    .font(.heroTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .minimumScaleFactor(0.7)
                HStack(spacing: Spacing.s) {
                    countChip(report.count(.good), status: .good)
                    countChip(report.count(.ok), status: .ok)
                    countChip(report.count(.attention), status: .attention)
                }
            }
            Spacer(minLength: 0)
            ZStack {
                ProgressRing(progress: Double(report.score ?? 0) / 100, color: Theme.onAccent, lineWidth: 12)
                VStack(spacing: 0) {
                    Text(report.score.map { "\($0)" } ?? "–")
                        .font(.number(34, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                    Text("von 100")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(width: 112, height: 112)
        }
        .highlightCard(padding: Spacing.l + 2)
    }

    private func countChip(_ count: Int, status: RatingStatus) -> some View {
        Label("\(count)", systemImage: status.icon)
            .font(.caption.weight(.bold))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, Spacing.s)
            .frame(minHeight: 28)
            .background(Capsule().fill(Theme.onHighlightSurface))
            .accessibilityLabel("\(count) \(status.title)")
    }

    private func goalsCard(recommended: NutritionGoals, current: NutritionGoals, input: HealthCheckInput) -> some View {
        let differs = HealthCheck.goalsDiffer(current: current, recommended: recommended)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            Overline(text: differs ? "Vorschlag für dich" : "Deine Ziele passen", color: Theme.accent)
            Text(differs ? "Ziele, die zu dir passen" : "Optimal eingestellt")
                .font(.cardTitle)
                .foregroundStyle(Theme.textPrimary)
            Text(personText(input))
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: Spacing.s) {
                goalRow("Kalorien", current: "\(current.calories)", recommended: "\(recommended.calories)", unit: "kcal", tint: Theme.calories)
                goalRow("Protein", current: "\(current.protein)", recommended: "\(recommended.protein)", unit: "g", tint: Theme.protein)
                goalRow("Kohlenhydrate", current: "\(current.carbs)", recommended: "\(recommended.carbs)", unit: "g", tint: Theme.carbs)
                goalRow("Fett", current: "\(current.fat)", recommended: "\(recommended.fat)", unit: "g", tint: Theme.fat)
                goalRow("Wasser", current: Fmt.liters(fromMilliliters: current.waterMl),
                        recommended: Fmt.liters(fromMilliliters: recommended.waterMl), unit: "l", tint: Theme.water)
            }
            HStack(spacing: Spacing.s) {
                Button {
                    showsGoalEditor = true
                } label: {
                    Label("Anpassen", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(.secondary)
                if differs {
                    Button {
                        guard let profile = profiles.first else { return }
                        withAnimation(.snappy) {
                            profile.apply(recommended)
                            try? context.save()
                            applied = true
                        }
                        Haptics.success()
                    } label: {
                        Label("Übernehmen", systemImage: "checkmark")
                    }
                    .buttonStyle(.primary)
                }
            }
            if applied && !differs {
                Label("Übernommen – deine Ringe nutzen jetzt die neuen Ziele.", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .card()
    }

    private func goalRow(_ title: String, current: String, recommended: String, unit: String, tint: Color) -> some View {
        HStack {
            Circle().fill(tint).frame(width: 8, height: 8)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            if current != recommended {
                Text("\(current) →")
                    .font(.number(14, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
            Text("\(recommended) \(unit)")
                .font(.number(15, weight: .bold))
                .foregroundStyle(current != recommended ? Theme.accent : Theme.textPrimary)
        }
    }

    private func personText(_ input: HealthCheckInput) -> String {
        var parts: [String] = []
        if let age = input.age { parts.append("\(age) Jahre") }
        if let height = input.heightCm { parts.append("\(Fmt.number(height)) cm") }
        if let weight = input.weightKg { parts.append("\(Fmt.weight(weight)) kg") }
        if input.sex != .unspecified { parts.append(input.sex.title.lowercased()) }
        parts.append("Alltag \(input.activity.title.lowercased())")
        return "Berechnet für \(parts.joined(separator: ", ")) und dein Ziel „\(input.goal.title)“ (Mifflin-St Jeor, Protein nach Ziel 1,8–2,2 g/kg)."
    }

    private func missingCard(_ missing: [String]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.s) {
                Image(systemName: "sparkles")
                    .foregroundStyle(Theme.accent2)
                Text("Mach den Check vollständig")
                    .font(.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
            }
            Text("Es fehlen noch: \(missing.joined(separator: ", ")). Je mehr Werte, desto genauer die Einschätzung.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Spacing.s) {
                Button {
                    Haptics.tap()
                    showsMeasurement = true
                } label: {
                    Label("Werte eintragen", systemImage: "plus")
                }
                .buttonStyle(.secondary)
                if healthDays.isEmpty {
                    NavigationLink {
                        HealthDataView()
                    } label: {
                        Label("Health verbinden", systemImage: "heart.text.square")
                    }
                    .buttonStyle(SecondaryButtonStyle(tint: Theme.textSecondary))
                }
            }
        }
        .card()
    }

    private func categoryCard(_ category: HealthCategory, items: [HealthRating]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Label(category.title, systemImage: category.icon)
                .font(.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            ForEach(items) { rating in
                RatingRow(rating: rating)
                if rating.id != items.last?.id {
                    Divider().overlay(Theme.stroke)
                }
            }
        }
        .card()
    }
}

/// Eine Bewertung: Ampel-Symbol, Wert, Einordnung, Tipp, Richtwert.
struct RatingRow: View {
    let rating: HealthRating

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: rating.status.icon)
                    .foregroundStyle(Self.color(rating.status))
                Text(rating.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(rating.value)
                    .font(.number(17, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
            }
            Text(rating.verdict)
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            Text(rating.advice)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(rating.reference)
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .accessibilityElement(children: .combine)
    }

    static func color(_ status: RatingStatus) -> Color {
        switch status {
        case .good: Theme.accent
        case .ok: Theme.recoveryMid
        case .attention: Theme.recoveryStrained
        }
    }
}

/// Tagesziele von Hand einstellen (aus „Dein Check“ und der Einrichtung erreichbar).
struct GoalsEditorView: View {
    @Bindable var profile: UserProfile
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                Stepper("Kalorien: \(profile.calorieGoal) kcal", value: $profile.calorieGoal, in: 1200...5000, step: 50)
                Stepper("Protein: \(profile.proteinGoal) g", value: $profile.proteinGoal, in: 40...300, step: 5)
                Stepper("Kohlenhydrate: \(profile.carbsGoal) g", value: $profile.carbsGoal, in: 50...700, step: 10)
                Stepper("Fett: \(profile.fatGoal) g", value: $profile.fatGoal, in: 20...200, step: 5)
                Stepper("Wasser: \(Fmt.liters(fromMilliliters: profile.waterGoalMl)) l", value: $profile.waterGoalMl, in: 1000...6000, step: 250)
            } footer: {
                Text("Änderst du später Gewicht, Alltag oder Ziel, schlägt dir „Dein Check“ neue Werte vor.")
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Tagesziele")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Fertig") {
                    Haptics.success()
                    dismiss()
                }
                .fontWeight(.bold)
            }
        }
    }
}

#Preview {
    NavigationStack {
        HealthCheckView()
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
