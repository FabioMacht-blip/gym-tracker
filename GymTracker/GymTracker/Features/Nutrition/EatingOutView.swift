import SwiftData
import SwiftUI

/// „Auswärts gegessen“: Restaurant-Gericht wählen statt raten – mit Durchschnittswerten und ehrlicher Spanne.
struct EatingOutView: View {
    var initialQuery = ""
    var onPick: (RestaurantDish) -> Void

    @Query(sort: \FoodItem.name) private var foods: [FoodItem]
    @State private var query = ""
    @State private var cuisine: Cuisine?
    @State private var didLoad = false

    private var results: [RestaurantDish] { EatingOut.search(query, cuisine: cuisine) }

    /// Zuletzt auswärts gegessen (neueste zuerst).
    private var recent: [RestaurantDish] {
        foods.filter { $0.brand == EatingOut.brand && $0.lastUsed != nil }
            .sorted { ($0.lastUsed ?? .distantPast) > ($1.lastUsed ?? .distantPast) }
            .compactMap { EatingOut.dish(named: $0.name) }
            .filter { dish in EatingOut.dishes.contains(dish) }
            .prefix(4)
            .map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                introCard
                searchField
                cuisineChips
                if query.isEmpty && cuisine == nil && !recent.isEmpty {
                    section("Zuletzt auswärts", dishes: recent)
                }
                if results.isEmpty {
                    EmptyStateView(
                        icon: "fork.knife",
                        title: "Kein passendes Gericht",
                        message: "Nimm das Ähnlichste – z. B. „Burger“ für einen Smash-Burger. Die Spanne zeigt, wie genau es ist."
                    )
                } else {
                    section(cuisine?.title ?? (query.isEmpty ? "Alle Gerichte" : "Treffer"), dishes: results)
                }
            }
            .padding(Spacing.screen)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .navigationTitle("Auswärts gegessen")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            query = initialQuery
        }
    }

    private var introCard: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            IllustrationTile(.cutlery, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text("Kein Etikett? Kein Problem.")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Wähle das Gericht und wie viel du gegessen hast. Die Werte sind Durchschnitte typischer Restaurant-Portionen – die Spanne zeigt dir ehrlich, wie genau das ist.")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    private var searchField: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.textSecondary)
            TextField("Döner, Pizza, Sushi …", text: $query)
                .submitLabel(.search)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.textTertiary)
                }
                .accessibilityLabel("Suche leeren")
            }
        }
        .padding(.horizontal, Spacing.m)
        .frame(height: 48)
        .background(RoundedRectangle(cornerRadius: Radius.button, style: .continuous).fill(Theme.card))
    }

    private var cuisineChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.s) {
                chip("Alle", isSelected: cuisine == nil) { cuisine = nil }
                ForEach(Cuisine.allCases) { item in
                    chip(item.shortTitle, isSelected: cuisine == item) { cuisine = cuisine == item ? nil : item }
                }
            }
        }
        .scrollClipDisabled()
    }

    private func chip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.snappy) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Theme.onAccent : Theme.textPrimary)
                .padding(.horizontal, Spacing.m)
                .frame(height: 38)
                .background(Capsule().fill(isSelected ? Theme.accentFill : Theme.card))
        }
        .buttonStyle(PressScaleStyle())
    }

    private func section(_ title: String, dishes: [RestaurantDish]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionHeader(title: title)
            VStack(spacing: 0) {
                ForEach(dishes) { dish in
                    Button {
                        Haptics.tap()
                        onPick(dish)
                    } label: {
                        DishRow(dish: dish)
                    }
                    .buttonStyle(.plain)
                    if dish != dishes.last {
                        Divider().overlay(Theme.stroke).padding(.leading, 56)
                    }
                }
            }
            .card()
        }
    }
}

/// Zeile: Bild, Name, Portion, kcal mit Spanne.
struct DishRow: View {
    let dish: RestaurantDish

    var body: some View {
        let estimate = EatingOut.estimate(dish)
        HStack(spacing: Spacing.m) {
            IllustrationTile(FoodIllustration.illustration(forName: dish.name), size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(dish.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text("\(Fmt.number(dish.grams)) \(dish.liquid ? "ml" : "g") · P \(Fmt.number(dish.protein)) g · \(Fmt.number(estimate.low))–\(Fmt.number(estimate.high)) kcal")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Spacing.s)
            VStack(alignment: .trailing, spacing: 0) {
                Text("~\(Fmt.number(dish.kcal))")
                    .font(.number(17, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("kcal")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(.vertical, Spacing.s)
        .contentShape(Rectangle())
    }
}

/// Ein Gericht eintragen: Portion, Extras, Spanne, Faustregeln.
struct EatingOutDishView: View {
    let dish: RestaurantDish
    var initialMealType: MealType = .suggested(for: AppClock.now)
    var day: Date = AppClock.now
    var onDone: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @State private var portion: PortionSize = .normal
    @State private var extras: Set<String> = []
    @State private var mealType: MealType = .lunch
    @State private var showsRules = false
    @State private var didLoad = false

    private var chosenExtras: [RestaurantDish] { EatingOut.extras.filter { extras.contains($0.name) } }
    private var total: DishEstimate { EatingOut.total(dish, portion: portion, extras: chosenExtras) }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                header
                estimateCard
                portionCard
                if !dish.liquid { extrasCard }
                rulesCard
                mealTypeCard
                Button {
                    save()
                } label: {
                    Label(dish.liquid && dish.countsAsWater ? "Eintragen + Wasser" : "Eintragen", systemImage: "checkmark")
                }
                .buttonStyle(.primary)
            }
            .padding(Spacing.screen)
        }
        .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
        .screenBackground()
        .navigationTitle("Schätzen")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            mealType = initialMealType
            if UserDefaults.standard.string(forKey: "initialTab") == "auswaerts" {
                showsRules = true
                extras = ["Extra Soße / Dressing"]
            }
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.m) {
            IllustrationTile(FoodIllustration.illustration(forName: dish.name), size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Overline(text: dish.cuisine.title)
                Text(dish.name)
                    .font(.system(size: 24, weight: .heavy).italic())
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var estimateCard: some View {
        let sum = total
        return VStack(alignment: .leading, spacing: Spacing.m) {
            Overline(text: "Geschätzt")
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("ca. \(Fmt.number(sum.kcal))")
                    .font(.number(40, weight: .heavy))
                    .contentTransition(.numericText(value: sum.kcal))
                Text("kcal")
                    .font(.headline.weight(.bold))
            }
            .foregroundStyle(Theme.onAccent)
            rangeBar(sum)
            HStack(spacing: Spacing.s) {
                macroChip("Protein", sum.protein, Theme.protein)
                macroChip("KH", sum.carbs, Theme.carbs)
                macroChip("Fett", sum.fat, Theme.fat)
            }
        }
        .highlightCard()
        .animation(.snappy, value: sum)
    }

    private func rangeBar(_ estimate: DishEstimate) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let span = max(estimate.high - estimate.low, 1)
                let position = (estimate.kcal - estimate.low) / span
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.onAccent.opacity(0.15))
                    Capsule().fill(Theme.onAccent.opacity(0.35))
                        .frame(width: width)
                    Circle()
                        .fill(Theme.onAccent)
                        .frame(width: 14, height: 14)
                        .offset(x: max(0, min(width - 14, width * position - 7)))
                }
            }
            .frame(height: 14)
            HStack {
                Text("\(Fmt.number(estimate.low)) kcal")
                Spacer()
                Text("wahrscheinlich dazwischen (±\(Int((dish.spread * 100).rounded())) %)")
                Spacer()
                Text("\(Fmt.number(estimate.high)) kcal")
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Theme.onAccent.opacity(0.7))
        }
    }

    private func macroChip(_ title: String, _ value: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(Fmt.number(value)) g")
                .font(.number(17, weight: .bold))
                .foregroundStyle(Theme.onAccent)
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.onAccent.opacity(0.7))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.s)
        .background(RoundedRectangle(cornerRadius: Radius.small, style: .continuous).fill(Theme.onHighlightSurface))
    }

    private var portionCard: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Wie viel hast du gegessen?")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            Picker("Portion", selection: $portion.animation(.snappy)) {
                ForEach(PortionSize.allCases) { size in
                    Text(size.title).tag(size)
                }
            }
            .pickerStyle(.segmented)
            Text("\(Fmt.number(EatingOut.estimate(dish, portion: portion).grams)) \(dish.liquid ? "ml" : "g") – normale Portion: \(Fmt.number(dish.grams)) \(dish.liquid ? "ml" : "g")")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .card()
    }

    private var extrasCard: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Noch dabei?")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            ForEach(EatingOut.extras) { extra in
                let isOn = extras.contains(extra.name)
                Button {
                    Haptics.selection()
                    withAnimation(.snappy) {
                        if isOn { extras.remove(extra.name) } else { extras.insert(extra.name) }
                    }
                } label: {
                    HStack {
                        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isOn ? Theme.accent : Theme.textTertiary)
                        Text(extra.name)
                            .font(.body.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text("+\(Fmt.number(extra.kcal)) kcal")
                            .font(.number(15, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private var rulesCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Button {
                Haptics.tap()
                withAnimation(.snappy) { showsRules.toggle() }
            } label: {
                HStack {
                    Label("So prüfst du die Menge mit der Hand", systemImage: "hand.raised.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent2)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.textTertiary)
                        .rotationEffect(.degrees(showsRules ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showsRules {
                ForEach(EatingOut.handRules) { rule in
                    HStack(alignment: .top, spacing: Spacing.m) {
                        Image(systemName: rule.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.accent2)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Theme.textPrimary)
                            Text(rule.text)
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .transition(.opacity)
                }
            }
        }
        .card()
    }

    private var mealTypeCard: some View {
        Picker("Mahlzeit", selection: $mealType) {
            ForEach(MealType.allCases) { type in
                Text(type.title).tag(type)
            }
        }
        .pickerStyle(.segmented)
    }

    private var entryDate: Date {
        let calendar = Calendar.gym
        if calendar.isDate(day, inSameDayAs: AppClock.now) { return AppClock.now }
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }

    private func save() {
        let created = EatingOut.log(dish, portion: portion, extras: chosenExtras, mealType: mealType, date: entryDate, in: context)
        Haptics.success()
        undo?.recordMeal(created, title: dish.name, kcal: total.kcal, in: context)
        onDone()
    }
}

#Preview {
    NavigationStack {
        EatingOutView { _ in }
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
