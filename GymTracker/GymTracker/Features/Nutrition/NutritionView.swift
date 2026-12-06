import SwiftData
import SwiftUI

struct NutritionView: View {
    @Environment(\.modelContext) private var context
    @Query private var profiles: [UserProfile]
    @Query(sort: \MealEntry.date) private var meals: [MealEntry]
    @Query(sort: \WaterEntry.date) private var water: [WaterEntry]

    private var calendar: Calendar { .gym }
    private var todaysMeals: [MealEntry] { meals.filter { calendar.isDate($0.date, inSameDayAs: AppClock.now) } }
    private var waterToday: Int {
        water.filter { calendar.isDate($0.date, inSameDayAs: AppClock.now) }.reduce(0) { $0 + $1.milliliters }
    }

    var body: some View {
        let profile = profiles.first
        let kcal = todaysMeals.reduce(0) { $0 + $1.kcal }
        let calorieGoal = Double(profile?.calorieGoal ?? 2600)

        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    VStack(spacing: Spacing.l) {
                        ZStack {
                            ProgressRing(progress: kcal / calorieGoal, color: Theme.calories, lineWidth: 18)
                                .frame(width: 180, height: 180)
                            VStack(spacing: 0) {
                                AnimatedNumber(value: max(calorieGoal - kcal, 0), font: .number(40))
                                    .foregroundStyle(Theme.textPrimary)
                                Text(kcal > calorieGoal ? "kcal drüber" : "kcal übrig")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, Spacing.s)

                        VStack(spacing: Spacing.m) {
                            MacroBar(title: "Protein", current: todaysMeals.reduce(0) { $0 + $1.protein }, goal: Double(profile?.proteinGoal ?? 150), color: Theme.protein)
                            MacroBar(title: "Kohlenhydrate", current: todaysMeals.reduce(0) { $0 + $1.carbs }, goal: Double(profile?.carbsGoal ?? 300), color: Theme.carbs)
                            MacroBar(title: "Fett", current: todaysMeals.reduce(0) { $0 + $1.fat }, goal: Double(profile?.fatGoal ?? 75), color: Theme.fat)
                        }
                    }
                    .card()

                    waterCard(goal: profile?.waterGoalMl ?? 3000)

                    ForEach(MealType.allCases) { type in
                        mealCard(type)
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.l)
            }
            .screenBackground()
            .floatingTabBarInset()
            .navigationTitle("Ernährung")
            .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
        }
    }

    private func waterCard(goal: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                Label("Wasser", systemImage: "drop.fill")
                    .font(.sectionTitle)
                    .foregroundStyle(Theme.water)
                Spacer()
                Text("\(Fmt.liters(fromMilliliters: waterToday)) / \(Fmt.liters(fromMilliliters: goal)) l")
                    .font(.number(17, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
            ProgressBar(progress: Double(waterToday) / Double(max(goal, 1)), color: Theme.water, height: 10)
            HStack(spacing: Spacing.s) {
                Button("+250 ml") { addWater(250) }
                    .buttonStyle(SecondaryButtonStyle(tint: Theme.water))
                Button("+500 ml") { addWater(500) }
                    .buttonStyle(SecondaryButtonStyle(tint: Theme.water))
            }
        }
        .card()
    }

    private func mealCard(_ type: MealType) -> some View {
        let entries = todaysMeals.filter { $0.mealType == type }
        let kcal = entries.reduce(0) { $0 + $1.kcal }
        return VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Label(type.title, systemImage: type.icon)
                    .font(.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(Fmt.number(kcal)) kcal")
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }
            if entries.isEmpty {
                Text("Noch nichts eingetragen")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textTertiary)
            } else {
                ForEach(entries) { entry in
                    HStack {
                        Text(entry.food?.name ?? "Lebensmittel")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textPrimary)
                        Text("\(Fmt.number(entry.grams)) g")
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                        Spacer()
                        Text("\(Fmt.number(entry.protein)) g P")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.protein)
                    }
                }
            }
        }
        .card()
    }

    private func addWater(_ ml: Int) {
        context.insert(WaterEntry(date: AppClock.now, milliliters: ml))
        try? context.save()
        Haptics.success()
    }
}

#Preview {
    NutritionView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
