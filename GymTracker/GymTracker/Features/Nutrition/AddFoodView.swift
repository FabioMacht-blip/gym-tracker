import SwiftData
import SwiftUI

/// Essen hinzufügen: suchen, Favoriten, zuletzt benutzt, scannen oder selbst anlegen.
struct AddFoodView: View {
    var mealType: MealType = .suggested(for: AppClock.now)
    var day: Date = AppClock.now
    /// Direkt mit dem Scanner starten (über „+“ → Scannen).
    var startsWithScanner = false
    /// Direkt mit dem Foto-Modus starten (über „+“ → Essen fotografieren).
    var startsWithPhoto = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \FoodItem.name) private var foods: [FoodItem]
    @Query(sort: \MealTemplate.createdAt, order: .reverse) private var templates: [MealTemplate]
    @Environment(UndoCenter.self) private var undo: UndoCenter?

    @State private var query = ""
    @State private var path = NavigationPath()
    @State private var newFood: NewFoodRequest?
    @State private var didAutoOpenScanner = false

    private enum Route: Hashable {
        case scanner
        case photo
        case amount(FoodItem)
        case estimate(FoodItem, Double)
        case eatingOut(String)
        case dish(RestaurantDish)
    }

    private struct NewFoodRequest: Identifiable {
        let id = UUID()
        let name: String
    }

    private var favorites: [FoodItem] { foods.filter(\.isFavorite) }
    private var recent: [FoodItem] { FoodSearch.recent(foods) }
    private var results: [FoodItem] { FoodSearch.results(foods, query: query) }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                actionsSection
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    if !savedMeals.isEmpty {
                        savedMealsSection
                    }
                    if !favorites.isEmpty {
                        foodSection("Favoriten", items: favorites, icon: "star.fill", tint: Theme.gold)
                    }
                    if !recent.isEmpty {
                        foodSection("Zuletzt", items: recent, icon: "clock.fill", tint: Theme.textSecondary)
                    }
                    foodSection("Grundnahrungsmittel", items: foods.filter { !$0.isCustom }, icon: "leaf.fill", tint: Theme.accent)
                } else if results.isEmpty {
                    Section {
                        EmptyStateView(
                            icon: "magnifyingglass",
                            title: "Nichts gefunden",
                            message: "„\(query)“ gibt es noch nicht. Leg es selbst an – grob geschätzt reicht.",
                            actionTitle: "„\(query)“ anlegen",
                            action: { newFood = NewFoodRequest(name: query) }
                        )
                        .listRowBackground(Color.clear)
                    }
                } else {
                    foodSection("Treffer", items: results, icon: "magnifyingglass", tint: Theme.accent)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .screenBackground()
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Lebensmittel suchen")
            .navigationTitle(mealType.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen") { dismiss() }
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .scanner:
                    ScanFoodView(mealType: mealType, day: day) { dismiss() }
                case .photo:
                    PhotoFoodView(
                        onChoose: { food, amount in
                            if let amount {
                                path.append(Route.estimate(food, amount))
                            } else {
                                path.append(Route.amount(food))
                            }
                        },
                        onCreate: { name in newFood = NewFoodRequest(name: name) },
                        onDish: { dish in path.append(Route.dish(dish)) },
                        onEatingOut: { path.append(Route.eatingOut("")) }
                    )
                case .amount(let food):
                    FoodAmountView(food: food, initialMealType: mealType, day: day) { dismiss() }
                case .estimate(let food, let amount):
                    FoodAmountView(food: food, initialMealType: mealType, day: day, initialAmount: amount) { dismiss() }
                case .eatingOut(let initialQuery):
                    EatingOutView(initialQuery: initialQuery) { dish in path.append(Route.dish(dish)) }
                case .dish(let dish):
                    EatingOutDishView(dish: dish, initialMealType: mealType, day: day) { dismiss() }
                }
            }
            .sheet(item: $newFood) { request in
                NavigationStack {
                    FoodEditorView(prefillName: request.name) { food in
                        newFood = nil
                        path.append(Route.amount(food))
                    }
                }
            }
            .onAppear {
                if startsWithScanner, !didAutoOpenScanner {
                    didAutoOpenScanner = true
                    path.append(Route.scanner)
                } else if startsWithPhoto, !didAutoOpenScanner {
                    didAutoOpenScanner = true
                    path.append(Route.photo)
                } else if UserDefaults.standard.string(forKey: "initialTab") == "auswaerts", !didAutoOpenScanner {
                    // Screenshot: Döner geschätzt, mit Spanne, Extra-Soße und Handregeln.
                    didAutoOpenScanner = true
                    path.append(Route.eatingOut(""))
                    if let doener = EatingOut.dish(named: "Döner Kebab") { path.append(Route.dish(doener)) }
                } else if UserDefaults.standard.string(forKey: "initialTab") == "bewertung", !didAutoOpenScanner {
                    // Screenshot: gescanntes Müsli mit Muskelaufbau-Bewertung, Tipps und Drehrad.
                    didAutoOpenScanner = true
                    let sample = FoodItem(name: "Schoko-Müsli", kcal: 430, protein: 8, carbs: 65, fat: 14)
                    sample.brand = "Beispielmarke"
                    sample.servingGrams = 60
                    path.append(Route.amount(sample))
                }
            }
        }
    }

    private var actionsSection: some View {
        Section {
            VStack(spacing: Spacing.s) {
                HStack(spacing: Spacing.s) {
                    actionTile("Scannen", icon: "barcode.viewfinder", tint: Theme.accent) {
                        path.append(Route.scanner)
                    }
                    actionTile("Foto", icon: "camera.viewfinder", tint: Theme.accent2) {
                        path.append(Route.photo)
                    }
                    actionTile("Selbst anlegen", icon: "square.and.pencil", tint: Theme.carbs) {
                        newFood = NewFoodRequest(name: query)
                    }
                }
                eatingOutButton
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    private var eatingOutButton: some View {
        Button {
            Haptics.tap()
            path.append(Route.eatingOut(query))
        } label: {
            HStack(spacing: Spacing.m) {
                IllustrationTile(.cutlery, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Auswärts gegessen")
                        .font(.system(.headline, design: .default, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Restaurant-Gericht schätzen – Döner, Pizza, Sushi …")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(Spacing.m)
            .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(Theme.stroke))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle())
    }

    private var savedMeals: [MealTemplate] {
        MealRepeat.sorted(templates, preferring: mealType).filter { !$0.sortedItems.isEmpty }
    }

    private var savedMealsSection: some View {
        Section {
            ForEach(savedMeals) { template in
                Button {
                    let created = MealRepeat.apply(template, to: day, mealType: mealType, in: context)
                    Haptics.success()
                    undo?.recordMeal(created, title: template.name, kcal: created.macros.kcal, in: context)
                    dismiss()
                } label: {
                    HStack(spacing: Spacing.m) {
                        IllustrationTile(template.sortedItems.first?.food.map { FoodIllustration.illustration(for: $0) } ?? .cutlery, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(template.name)
                                .font(.system(.body, design: .default, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(template.sortedItems.compactMap { $0.food?.name }.joined(separator: ", "))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: Spacing.s)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(Fmt.number(template.kcal))
                                .font(.number(17, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                            Text("kcal · \(Fmt.number(template.protein)) g P")
                                .font(.caption2)
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .listRowBackground(Theme.card)
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        context.delete(template)
                        try? context.save()
                        Haptics.tap()
                    } label: {
                        Label("Löschen", systemImage: "trash")
                    }
                }
            }
        } header: {
            Label("Gespeicherte Mahlzeiten", systemImage: "bookmark.fill")
                .foregroundStyle(Theme.accent2)
        } footer: {
            Text("Antippen trägt alles auf einmal ein. Speichern: Ernährung › Mahlzeit › „…“.")
        }
    }

    private func actionTile(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(spacing: Spacing.s) {
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(.subheadline, design: .default, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: 92)
            .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(Theme.stroke))
        }
        .buttonStyle(PressScaleStyle())
    }

    private func foodSection(_ title: String, items: [FoodItem], icon: String, tint: Color) -> some View {
        Section {
            ForEach(items) { food in
                Button {
                    path.append(Route.amount(food))
                } label: {
                    FoodRow(food: food)
                }
                .listRowBackground(Theme.card)
                .swipeActions(edge: .trailing) {
                    if food.isCustom {
                        Button(role: .destructive) {
                            delete(food)
                        } label: {
                            Label("Löschen", systemImage: "trash")
                        }
                    }
                    Button {
                        food.isFavorite.toggle()
                        try? context.save()
                    } label: {
                        Label("Favorit", systemImage: food.isFavorite ? "star.slash" : "star")
                    }
                    .tint(Theme.gold)
                }
            }
        } header: {
            Label(title, systemImage: icon)
                .foregroundStyle(tint)
        }
    }

    private func delete(_ food: FoodItem) {
        // Einträge behalten ihre Werte nicht ohne Lebensmittel – daher nur löschen, wenn unbenutzt.
        let entries = (try? context.fetch(FetchDescriptor<MealEntry>())) ?? []
        let inTemplates = templates.contains { $0.sortedItems.contains { $0.food?.persistentModelID == food.persistentModelID } }
        let used = inTemplates || entries.contains { $0.food?.persistentModelID == food.persistentModelID }
        if !used {
            context.delete(food)
        } else {
            food.isFavorite = false
            food.lastUsed = nil
        }
        try? context.save()
        Haptics.tap()
    }
}

/// Zeile mit Name, Marke und Nährwerten pro 100 g.
struct FoodRow: View {
    let food: FoodItem

    var body: some View {
        HStack(spacing: Spacing.m) {
            IllustrationTile(FoodIllustration.illustration(for: food), size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(food.name)
                    .font(.system(.body, design: .default, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                HStack(spacing: Spacing.s) {
                    if !food.brand.isEmpty {
                        Text(food.brand)
                    }
                    Text("P \(Fmt.number(food.proteinPer100g)) · K \(Fmt.number(food.carbsPer100g)) · F \(Fmt.number(food.fatPer100g))")
                }
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
            }
            Spacer(minLength: Spacing.s)
            VStack(alignment: .trailing, spacing: 0) {
                Text(Fmt.number(food.kcalPer100g))
                    .font(.number(17, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("kcal/100 \(food.unit)")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

#Preview {
    AddFoodView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
