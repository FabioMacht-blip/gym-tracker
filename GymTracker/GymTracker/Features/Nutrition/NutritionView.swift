import SwiftData
import SwiftUI

struct NutritionView: View {
    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @Query private var profiles: [UserProfile]
    @Query(sort: \MealEntry.date) private var meals: [MealEntry]
    @Query(sort: \WaterEntry.date) private var water: [WaterEntry]
    @Query(sort: \MealTemplate.createdAt, order: .reverse) private var templates: [MealTemplate]

    @State private var day: Date = AppClock.now
    @State private var addRequest: AddRequest?
    @State private var editing: MealEntry?
    @State private var savingTemplate: MealType?
    @State private var templateName = ""

    private struct AddRequest: Identifiable {
        let id = UUID()
        let mealType: MealType
        var scanner = false
    }

    private var calendar: Calendar { .gym }
    private var isToday: Bool { calendar.isDate(day, inSameDayAs: AppClock.now) }
    private var todaysMeals: [MealEntry] { meals.filter { calendar.isDate($0.date, inSameDayAs: day) } }
    private var waterToday: Int {
        water.filter { calendar.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + $1.milliliters }
    }

    var body: some View {
        let profile = profiles.first
        let totals = todaysMeals.macros
        let kcal = totals.kcal
        let calorieGoal = Double(profile?.calorieGoal ?? 2600)

        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.l) {
                    daySwitcher

                    VStack(spacing: Spacing.l) {
                        ZStack {
                            ProgressRing(progress: kcal / calorieGoal, color: Theme.calories, lineWidth: 18)
                                .frame(width: 180, height: 180)
                            VStack(spacing: 0) {
                                AnimatedNumber(value: abs(calorieGoal - kcal), font: .number(40))
                                    .foregroundStyle(Theme.textPrimary)
                                Text(kcal > calorieGoal ? "kcal drüber" : "kcal übrig")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.textSecondary)
                                Text("\(Fmt.number(kcal)) / \(Fmt.number(calorieGoal))")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Theme.textTertiary)
                                    .padding(.top, 2)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, Spacing.s)

                        VStack(spacing: Spacing.m) {
                            MacroBar(title: "Protein", current: totals.protein, goal: Double(profile?.proteinGoal ?? 150), color: Theme.protein)
                            MacroBar(title: "Kohlenhydrate", current: totals.carbs, goal: Double(profile?.carbsGoal ?? 300), color: Theme.carbs)
                            MacroBar(title: "Fett", current: totals.fat, goal: Double(profile?.fatGoal ?? 75), color: Theme.fat)
                        }

                        HStack(spacing: Spacing.s) {
                            Button {
                                addRequest = AddRequest(mealType: .suggested(for: AppClock.now), scanner: true)
                            } label: {
                                Label("Scannen", systemImage: "barcode.viewfinder")
                            }
                            .buttonStyle(.primary)
                            Button {
                                addRequest = AddRequest(mealType: .suggested(for: AppClock.now))
                            } label: {
                                Label("Suchen", systemImage: "magnifyingglass")
                            }
                            .buttonStyle(.secondary)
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
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        ActivityHistoryView()
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel("Verlauf & zurücksetzen")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        NutritionHistoryView()
                    } label: {
                        Image(systemName: "chart.bar.xaxis")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel("Ernährung im Rückblick")
                }
            }
            .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
            .sheet(item: $addRequest) { request in
                AddFoodView(mealType: request.mealType, day: day, startsWithScanner: request.scanner)
            }
            .alert("Mahlzeit speichern", isPresented: Binding(
                get: { savingTemplate != nil },
                set: { if !$0 { savingTemplate = nil } }
            )) {
                TextField("Name, z. B. Proteinfrühstück", text: $templateName)
                Button("Abbrechen", role: .cancel) { savingTemplate = nil }
                Button("Speichern") { saveTemplate() }
            } message: {
                Text("Alles aus dieser Mahlzeit wird gespeichert. Danach trägst du sie mit einem Tipp wieder ein – unter der Mahlzeit oder beim Hinzufügen.")
            }
            .sheet(item: $editing) { entry in
                NavigationStack {
                    if let food = entry.food {
                        FoodAmountView(food: food, entry: entry, day: day) { editing = nil }
                    }
                }
            }
        }
    }

    // MARK: Tag wählen

    private var daySwitcher: some View {
        HStack {
            dayButton("chevron.left", offset: -1)
            Spacer()
            VStack(spacing: 0) {
                Text(isToday ? "Heute" : Fmt.weekdayDayMonth(day))
                    .font(.system(.headline, design: .default, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                if !isToday {
                    Button("Zurück zu heute") {
                        withAnimation(.snappy) { day = AppClock.now }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }
            }
            Spacer()
            dayButton("chevron.right", offset: 1)
                .disabled(isToday)
                .opacity(isToday ? 0.3 : 1)
        }
    }

    private func dayButton(_ icon: String, offset: Int) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.snappy) {
                day = calendar.date(byAdding: .day, value: offset, to: day) ?? day
            }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.card))
        }
        .buttonStyle(PressScaleStyle())
    }

    private func waterCard(goal: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: Spacing.s) {
                    IllustrationTile(.water, size: 32)
                    Text("Wasser")
                        .font(.sectionTitle)
                        .foregroundStyle(Theme.water)
                }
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
        let kcal = entries.macros.kcal
        let previous = MealRepeat.previousDay(meals, of: type, before: day)
        let suggestions = MealRepeat.sorted(templates, preferring: type).filter { $0.mealType == type && !$0.sortedItems.isEmpty }
        return VStack(alignment: .leading, spacing: Spacing.s) {
            HStack {
                Label(type.title, systemImage: type.icon)
                    .font(.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(Fmt.number(kcal)) kcal")
                    .font(.number(15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                mealMenu(type, entries: entries, previous: previous)
                Button {
                    Haptics.tap()
                    addRequest = AddRequest(mealType: type)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Theme.accentFill))
                }
                .buttonStyle(PressScaleStyle())
                .padding(.leading, Spacing.xs)
                .accessibilityLabel("\(type.title) hinzufügen")
            }
            if entries.isEmpty {
                if previous.isEmpty && suggestions.isEmpty {
                    Text("Noch nichts eingetragen")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textTertiary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.s) {
                            if !previous.isEmpty {
                                repeatChip("Wie gestern", detail: "\(Fmt.number(previous.macros.kcal)) kcal", icon: "arrow.counterclockwise") {
                                    repeatYesterday(type, entries: previous)
                                }
                            }
                            ForEach(suggestions.prefix(3)) { template in
                                repeatChip(template.name, detail: "\(Fmt.number(template.kcal)) kcal", icon: "bookmark.fill") {
                                    apply(template, as: type)
                                }
                            }
                        }
                    }
                    .scrollClipDisabled()
                }
            } else {
                ForEach(entries) { entry in
                    Button {
                        editing = entry
                    } label: {
                        entryRow(entry)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button {
                            editing = entry
                        } label: {
                            Label("Bearbeiten", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            withAnimation(.snappy) {
                                context.delete(entry)
                                try? context.save()
                            }
                        } label: {
                            Label("Löschen", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .card()
    }

    // MARK: Wiederholen

    private func mealMenu(_ type: MealType, entries: [MealEntry], previous: [MealEntry]) -> some View {
        Menu {
            if !previous.isEmpty {
                Button {
                    repeatYesterday(type, entries: previous)
                } label: {
                    Label("Wie gestern eintragen", systemImage: "arrow.counterclockwise")
                }
            }
            if !entries.isEmpty {
                Button {
                    templateName = ""
                    savingTemplate = type
                } label: {
                    Label("Als Mahlzeit speichern", systemImage: "bookmark")
                }
            }
            let saved = MealRepeat.sorted(templates, preferring: type).filter { !$0.sortedItems.isEmpty }
            if !saved.isEmpty {
                Section("Gespeicherte Mahlzeiten") {
                    ForEach(saved) { template in
                        Button {
                            apply(template, as: type)
                        } label: {
                            Label("\(template.name) · \(Fmt.number(template.kcal)) kcal", systemImage: "bookmark.fill")
                        }
                    }
                }
            }
            if previous.isEmpty && entries.isEmpty && saved.isEmpty {
                Text("Trag etwas ein – danach kannst du es hier speichern und wiederholen.")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(Theme.cardRaised))
        }
        .accessibilityLabel("\(type.title): wiederholen oder speichern")
    }

    private func repeatChip(_ title: String, detail: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: Spacing.xs + 2) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.accent)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 40)
            .background(Capsule().fill(Theme.cardRaised))
        }
        .buttonStyle(PressScaleStyle())
    }

    private func repeatYesterday(_ type: MealType, entries: [MealEntry]) {
        let created = withAnimation(.snappy) {
            MealRepeat.copy(entries, to: day, mealType: type, in: context)
        }
        guard !created.isEmpty else { return }
        Haptics.success()
        undo?.recordMeal(created, title: "\(type.title) wie gestern", kcal: created.macros.kcal, in: context)
    }

    private func apply(_ template: MealTemplate, as type: MealType) {
        let created = withAnimation(.snappy) {
            MealRepeat.apply(template, to: day, mealType: type, in: context)
        }
        guard !created.isEmpty else { return }
        Haptics.success()
        undo?.recordMeal(created, title: template.name, kcal: created.macros.kcal, in: context)
    }

    private func saveTemplate() {
        guard let type = savingTemplate else { return }
        let entries = MealRepeat.entries(todaysMeals, of: type, on: day)
        if MealRepeat.saveTemplate(named: templateName, mealType: type, from: entries, in: context) != nil {
            Haptics.success()
        }
        savingTemplate = nil
    }

    private func entryRow(_ entry: MealEntry) -> some View {
        HStack(spacing: Spacing.m) {
            IllustrationTile(entry.food.map { FoodIllustration.illustration(for: $0) } ?? .cutlery, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.food?.name ?? "Lebensmittel")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text("\(Fmt.number(entry.grams)) \(entry.food?.unit ?? "g") · \(Fmt.number(entry.protein)) g Protein")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Text("\(Fmt.number(entry.kcal)) kcal")
                .font(.number(14, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
        }
        .padding(.vertical, Spacing.xs)
        .contentShape(Rectangle())
    }

    private func addWater(_ ml: Int) {
        let date = isToday ? AppClock.now : (calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day)
        let entry = WaterEntry(date: date, milliliters: ml)
        context.insert(entry)
        try? context.save()
        Haptics.success()
        undo?.recordWater(entry, in: context)
    }
}

#Preview {
    NutritionView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
