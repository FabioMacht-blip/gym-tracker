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
    @State private var showsDial = false
    @State private var showsImprovements = false
    /// Vorgeschlagene Ergänzungen (Katalogname → Gramm), die mit eingetragen werden.
    @State private var addOns: [String: Double] = [:]
    @AppStorage(Creatine.doseKey) private var creatineDose = Creatine.defaultDose
    @Query(sort: \MealEntry.date, order: .reverse) private var meals: [MealEntry]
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
                if food.isCreatine { creatineCard }
                if showsDrinkMode { drinkModeCard }
                if entry == nil, food.isCustom, !food.canCountAsWater, !food.isCreatine { markAsDrinkButton }
                amountCard
                if countsFood {
                    if food.isCreatine {
                        mealTypePicker
                    } else {
                        macroCard
                        if let rating { ratingCard(rating) }
                        mealTypePicker
                    }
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
        .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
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
        .onChange(of: food.isLiquid) { _, liquid in
            // Nachträglich als Getränk erkannt (Scanner frischt im Hintergrund auf).
            if liquid, entry == nil { drinkMode = food.suggestedDrinkMode }
        }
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
                    if food.isCreatine {
                        quickChip("Tagesdosis (\(Fmt.weight(creatineDose)) g)", value: creatineDose)
                    } else if let serving = food.servingGrams {
                        quickChip("1 Portion (\(Fmt.number(serving)) \(unit))", value: serving)
                        quickChip("2 Portionen", value: serving * 2)
                    }
                    ForEach(quickAmounts, id: \.self) { value in
                        quickChip("\(Fmt.number(value)) \(unit)", value: value)
                    }
                }
            }
            if showsDial {
                VStack(spacing: Spacing.xs) {
                    RulerDial(value: $amount, range: 0...dialMax, majorEvery: food.isCreatine ? 5 : 10)
                    Text("Wischen: 1 \(unit) pro Strich")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            HStack {
                Spacer()
                Button {
                    Haptics.tap()
                    amountFocused = false
                    withAnimation(.snappy) { showsDial.toggle() }
                } label: {
                    Label(showsDial ? "Fertig" : "Individuell", systemImage: showsDial ? "checkmark" : "dial.medium")
                }
                .buttonStyle(.chip(showsDial ? Theme.accent : Theme.textSecondary))
                .accessibilityHint("Menge grammgenau mit einem Drehrad einstellen")
            }
        }
        .card()
    }

    private var dialMax: Int {
        if food.isCreatine { return 50 }
        return isDrink ? 3000 : 2000
    }

    // MARK: Creatin

    private var creatineStatus: CreatineStatus {
        let since = Calendar.gym.date(byAdding: .day, value: -40, to: AppClock.now) ?? AppClock.now
        let intakes = meals.lazy
            .filter { $0.date >= since && $0.food?.isCreatine == true && $0.persistentModelID != entry?.persistentModelID }
            .map { CreatineIntake(date: $0.date, grams: $0.grams) }
        return CreatineTracker.status(intakes: Array(intakes), dose: creatineDose, now: AppClock.now)
    }

    private var creatineCard: some View {
        let status = creatineStatus
        let after = status.todayGrams + (Calendar.gym.isDate(day, inSameDayAs: AppClock.now) ? amount : 0)
        return HStack(spacing: Spacing.m) {
            Image(systemName: status.isDoneToday ? "checkmark.circle.fill" : "pills.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.accent.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                Text(status.isDoneToday ? "Tagesdosis schon genommen" : "Creatin heute: \(Fmt.weight(status.todayGrams)) / \(Fmt.weight(status.dose)) g")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text(status.isDoneToday
                     ? "Heute schon \(Fmt.weight(status.todayGrams)) g – mehr bringt keinen Vorteil."
                     : (CreatineTracker.isDone(after, dose: status.dose) ? "Mit dieser Menge ist die Tagesdosis erreicht." : "Zählt für deine tägliche Creatin-Dosis."))
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card()
    }

    // MARK: Muskelaufbau-Bewertung

    private var rating: MuscleRating? { MuscleFoodRating.rate(food.nutrients) }

    private func gradeColor(_ grade: MuscleGrade) -> Color {
        switch grade {
        case .great, .good: Theme.accent
        case .okay: Theme.recoveryMid
        case .weak: Theme.streak
        }
    }

    private func ratingCard(_ rating: MuscleRating) -> some View {
        let color = gradeColor(rating.grade)
        let improvements = entry == nil ? MuscleFoodRating.improvements(for: food.nutrients, amount: amount) : []
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.m) {
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(color))
                VStack(alignment: .leading, spacing: 2) {
                    Text("MUSKELAUFBAU")
                        .font(.overline)
                        .foregroundStyle(Theme.textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                        Text(rating.grade.title)
                            .font(.system(size: 20, weight: .heavy).italic())
                            .foregroundStyle(color)
                        Text("\(rating.score)/100")
                            .font(.number(13, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                gradeBar(rating.grade, color: color)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(rating.proteinText)
                if let problem = rating.problem { Text(problem.text) }
                if amount > 0 { Text(MuscleFoodRating.portionText(protein: macros.protein)) }
            }
            .font(.caption)
            .foregroundStyle(Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)

            if !improvements.isEmpty {
                if showsImprovements {
                    VStack(spacing: Spacing.s) {
                        ForEach(improvements) { improvement in
                            improvementRow(improvement)
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                Button {
                    Haptics.tap()
                    withAnimation(.snappy) { showsImprovements.toggle() }
                } label: {
                    Label(showsImprovements ? "Tipps ausblenden" : "Besser machen?", systemImage: showsImprovements ? "chevron.up" : "lightbulb")
                }
                .buttonStyle(.chip(Theme.accent))
            }
        }
        .card()
        .accessibilityElement(children: .contain)
    }

    private func gradeBar(_ grade: MuscleGrade, color: Color) -> some View {
        HStack(spacing: 3) {
            ForEach(MuscleGrade.allCases, id: \.rawValue) { step in
                Capsule()
                    .fill(step <= grade ? color : Theme.cardRaised)
                    .frame(width: 10, height: 6 + CGFloat(step.rawValue) * 4)
            }
        }
        .frame(height: 20, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func improvementRow(_ improvement: FoodImprovement) -> some View {
        let isAdded: Bool = {
            if case .addPartner(let name, _) = improvement.kind { return addOns[name] != nil }
            return false
        }()
        return HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: isAdded ? "checkmark.circle.fill" : improvement.icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isAdded ? Theme.accent : Theme.textSecondary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(improvement.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(improvement.detail)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            switch improvement.kind {
            case .addPartner(let name, let grams):
                Button(isAdded ? "Dabei" : "Dazu") {
                    Haptics.selection()
                    withAnimation(.snappy) {
                        if isAdded { addOns[name] = nil } else { addOns[name] = grams }
                    }
                }
                .buttonStyle(.chip(isAdded ? Theme.accent : Theme.textSecondary))
            case .smallerPortion(let value):
                Button("Übernehmen") {
                    Haptics.selection()
                    withAnimation(.snappy) { amount = value }
                }
                .buttonStyle(.chip(Theme.textSecondary))
            case .tip:
                EmptyView()
            }
        }
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.cardRaised))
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
    private var step: Double {
        if food.isCreatine { return 1 }
        return isDrink ? 50 : 10
    }

    private var quickAmounts: [Double] {
        if food.isCreatine { return [3, 5, 10].filter { $0 != creatineDose } }
        return isDrink ? [250, 330, 500, 750, 1000] : [50, 100, 150, 200, 250]
    }

    private var saveTitle: String {
        if entry != nil { return "Speichern" }
        let mode: DrinkMode = showsDrinkMode ? drinkMode : .food
        switch mode {
        case .food where !addOns.isEmpty: return addOns.count == 1 ? "Eintragen + 1 Ergänzung" : "Eintragen + \(addOns.count) Ergänzungen"
        case .food: return "Eintragen"
        case .water: return "Zum Wasser hinzufügen"
        case .both: return "Eintragen + Wasser"
        }
    }

    /// Für Produkte, die nicht als Getränk erkannt wurden (z. B. früher gescannt).
    private var markAsDrinkButton: some View {
        Button {
            Haptics.selection()
            withAnimation(.snappy) {
                food.isLiquid = true
                drinkMode = food.kcalPer100g <= 5 ? .water : .both
                amount = food.servingGrams ?? 500
            }
            if food.modelContext != nil { try? context.save() }
        } label: {
            Label("Das ist ein Getränk – auch zum Wasser zählen", systemImage: "drop.fill")
                .font(.subheadline.weight(.semibold))
        }
        .buttonStyle(SecondaryButtonStyle(tint: Theme.water))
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
            if UserDefaults.standard.string(forKey: "initialTab") == "bewertung" {
                showsDial = true
                showsImprovements = true
            }
            if food.isCreatine {
                amount = initialAmount ?? creatineDose
            } else {
                amount = initialAmount ?? food.servingGrams ?? (food.canCountAsWater && drinkMode.countsWater ? 500 : 100)
            }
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
                for (name, grams) in addOns.sorted(by: { $0.key < $1.key }) {
                    guard let partner = catalogFood(named: name) else { continue }
                    partner.lastUsed = AppClock.now
                    let extra = MealEntry(date: entryDate, mealType: mealType, food: partner, grams: grams)
                    context.insert(extra)
                    created.append(extra)
                    kcal += extra.kcal
                }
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

    /// Mitgeliefertes Lebensmittel für eine Ergänzung (wird angelegt, falls es fehlt).
    private func catalogFood(named name: String) -> FoodItem? {
        let descriptor = FetchDescriptor<FoodItem>(predicate: #Predicate { $0.name == name && !$0.isCustom })
        if let existing = try? context.fetch(descriptor).first { return existing }
        guard let basic = FoodCatalog.basics.first(where: { $0.name == name }) else { return nil }
        let item = FoodItem(name: basic.name, kcal: basic.kcal, protein: basic.protein, carbs: basic.carbs, fat: basic.fat)
        item.servingGrams = basic.serving
        item.isLiquid = basic.liquid
        item.isCustom = false
        context.insert(item)
        return item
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
