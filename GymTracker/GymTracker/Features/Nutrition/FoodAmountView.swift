import SwiftData
import SwiftUI

/// Menge wählen und eintragen – für neue Einträge und zum Bearbeiten bestehender.
struct FoodAmountView: View {
    let food: FoodItem
    /// Bearbeiten eines vorhandenen Eintrags (sonst neuer Eintrag).
    var entry: MealEntry?
    var initialMealType: MealType = .suggested(for: AppClock.now)
    var day: Date = AppClock.now
    /// Vorgeschlagene Menge (z. B. Portion aus dem Foto), sonst Portion bzw. 100 g.
    var initialAmount: Double?
    var onDone: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @State private var amount: Double = 100
    @State private var mealType: MealType = .snack
    @State private var drinkMode: DrinkMode = .food
    @State private var showsEditor = false
    @State private var didLoad = false
    @FocusState private var amountFocused: Bool

    private var macros: Macros { Macros(food: food, amount: amount) }
    /// Auswahl „Essen / Wasser / Beides“ nur bei neuen Einträgen von Getränken.
    private var showsDrinkMode: Bool { entry == nil && food.canCountAsWater }
    private var countsFood: Bool { !showsDrinkMode || drinkMode.countsFood }
    private var unit: String { showsDrinkMode && drinkMode.countsWater ? "ml" : food.unit }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                header
                if showsDrinkMode { drinkModeCard }
                amountCard
                if countsFood {
                    macroCard
                    mealTypePicker
                } else {
                    waterInfoCard
                }
                Button {
                    save()
                } label: {
                    Label(saveTitle, systemImage: countsFood ? "checkmark" : "drop.fill")
                }
                .buttonStyle(.primary)
                .disabled(amount <= 0)

                if entry != nil {
                    Button(role: .destructive) {
                        deleteEntry()
                    } label: {
                        Label("Eintrag löschen", systemImage: "trash")
                    }
                    .buttonStyle(SecondaryButtonStyle(tint: Theme.recoveryStrained))
                }
            }
            .padding(Spacing.screen)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .navigationTitle(entry == nil ? "Menge" : "Eintrag bearbeiten")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptics.selection()
                    food.isFavorite.toggle()
                    if food.modelContext != nil { try? context.save() }
                } label: {
                    Image(systemName: food.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(food.isFavorite ? Theme.gold : Theme.textSecondary)
                }
                .accessibilityLabel(food.isFavorite ? "Aus Favoriten entfernen" : "Zu Favoriten")
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") { amountFocused = false }
            }
        }
        .sheet(isPresented: $showsEditor) {
            NavigationStack {
                FoodEditorView(food: food) { _ in showsEditor = false }
            }
        }
        .onAppear(perform: load)
    }

    // MARK: Teile

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if !food.brand.isEmpty {
                Overline(text: food.brand)
            }
            Text(food.name)
                .font(.system(size: 26, weight: .heavy).italic())
                .foregroundStyle(Theme.textPrimary)
            HStack {
                Text("\(Fmt.number(food.kcalPer100g)) kcal pro 100 \(food.unit)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Button("Nährwerte ändern") { showsEditor = true }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var amountCard: some View {
        VStack(spacing: Spacing.m) {
            HStack(spacing: Spacing.m) {
                stepButton("minus") { amount = max(0, amount - step) }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    TextField("0", value: $amount, format: .number.precision(.fractionLength(0...1)).locale(Fmt.locale))
                        .keyboardType(.decimalPad)
                        .focused($amountFocused)
                        .multilineTextAlignment(.trailing)
                        .font(.number(40, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize()
                    Text(unit)
                        .font(.number(20, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { amountFocused = true }
                stepButton("plus") { amount += step }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.s) {
                    if let serving = food.servingGrams {
                        quickChip("1 Portion (\(Fmt.number(serving)) \(unit))", value: serving)
                        quickChip("2 Portionen", value: serving * 2)
                    }
                    ForEach(quickAmounts, id: \.self) { value in
                        quickChip("\(Fmt.number(value)) \(unit)", value: value)
                    }
                }
            }
        }
        .card()
    }

    private var macroCard: some View {
        let m = macros
        return HStack(spacing: 0) {
            macroColumn("Kalorien", value: m.kcal, unit: "kcal", color: Theme.calories)
            macroColumn("Protein", value: m.protein, unit: "g", color: Theme.protein)
            macroColumn("Kohlenh.", value: m.carbs, unit: "g", color: Theme.carbs)
            macroColumn("Fett", value: m.fat, unit: "g", color: Theme.fat)
        }
        .card()
    }

    private func macroColumn(_ title: String, value: Double, unit: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(Fmt.number(value))
                .font(.number(22, weight: .bold))
                .foregroundStyle(color)
                .contentTransition(.numericText(value: value))
                .animation(.snappy, value: value)
            Text("\(unit) \(title)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private var mealTypePicker: some View {
        Picker("Mahlzeit", selection: $mealType) {
            ForEach(MealType.allCases) { type in
                Text(type.title).tag(type)
            }
        }
        .pickerStyle(.segmented)
    }

    private var isDrink: Bool { food.isLiquid || (showsDrinkMode && drinkMode.countsWater) }
    private var step: Double { isDrink ? 50 : 10 }
    private var quickAmounts: [Double] { isDrink ? [250, 330, 500, 750, 1000] : [50, 100, 150, 200, 250] }

    private var saveTitle: String {
        if entry != nil { return "Speichern" }
        let mode: DrinkMode = showsDrinkMode ? drinkMode : .food
        switch mode {
        case .food: return "Eintragen"
        case .water: return "Zum Wasser hinzufügen"
        case .both: return "Eintragen + Wasser"
        }
    }

    /// Essen, Wasser oder beides – wird pro Produkt gemerkt.
    private var drinkModeCard: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Zählen als")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            Picker("Zählen als", selection: $drinkMode) {
                ForEach(DrinkMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            Text(drinkModeHint)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private var drinkModeHint: String {
        switch drinkMode {
        case .food: "Kommt ins Ernährungs-Log (Kalorien und Makros), nicht in den Wasser-Ring."
        case .water: "Kommt direkt in den Wasser-Ring, ohne Kalorien."
        case .both: "Nährwerte ins Ernährungs-Log und die Menge zusätzlich in den Wasser-Ring."
        }
    }

    private var waterInfoCard: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: "drop.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.water)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.water.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                Text("+\(Fmt.number(amount)) ml Wasser")
                    .font(.number(22, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText(value: amount))
                    .animation(.snappy, value: amount)
                Text("Zählt nur für dein Trinkziel")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
        }
        .card()
    }

    private func quickChip(_ title: String, value: Double) -> some View {
        Button(title) {
            Haptics.selection()
            withAnimation(.snappy) { amount = value }
        }
        .buttonStyle(.chip(amount == value ? Theme.accent : Theme.textSecondary))
    }

    private func stepButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.snappy) { action() }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: Metrics.minTap, height: Metrics.minTap)
                .background(Circle().fill(Theme.cardRaised))
        }
        .buttonStyle(PressScaleStyle())
    }

    // MARK: Aktionen

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let entry {
            amount = entry.grams
            mealType = entry.mealType
        } else {
            mealType = initialMealType
            drinkMode = food.suggestedDrinkMode
            amount = initialAmount ?? food.servingGrams ?? (food.canCountAsWater && drinkMode.countsWater ? 500 : 100)
        }
    }

    private func save() {
        guard amount > 0 else { return }
        if food.modelContext == nil {
            context.insert(food)
        }
        food.lastUsed = AppClock.now
        if let entry {
            entry.grams = amount
            entry.mealTypeRaw = mealType.rawValue
        } else {
            let mode = showsDrinkMode ? drinkMode : .food
            if showsDrinkMode { food.drinkModeRaw = mode.rawValue }
            var created: [any PersistentModel] = []
            var kcal = 0.0
            if mode.countsFood {
                let meal = MealEntry(date: entryDate, mealType: mealType, food: food, grams: amount)
                context.insert(meal)
                created.append(meal)
                kcal = meal.kcal
            }
            if mode.countsWater {
                let water = WaterEntry(date: entryDate, milliliters: Int(amount.rounded()))
                context.insert(water)
                created.append(water)
            }
            try? context.save()
            undo?.recordMeal(created, title: food.name, kcal: kcal, in: context)
        }
        try? context.save()
        Haptics.success()
        onDone()
    }

    /// Für vergangene Tage: Eintrag auf 12 Uhr des gewählten Tages legen.
    private var entryDate: Date {
        let calendar = Calendar.gym
        if calendar.isDate(day, inSameDayAs: AppClock.now) { return AppClock.now }
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }

    private func deleteEntry() {
        guard let entry else { return }
        context.delete(entry)
        try? context.save()
        Haptics.tap()
        onDone()
    }
}

#Preview {
    NavigationStack {
        FoodAmountView(food: FoodItem(name: "Skyr", kcal: 63, protein: 11, carbs: 4, fat: 0.2)) {}
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
