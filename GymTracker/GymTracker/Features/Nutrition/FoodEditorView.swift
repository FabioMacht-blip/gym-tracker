import SwiftData
import SwiftUI

/// Eigenes Lebensmittel anlegen oder Nährwerte korrigieren (z. B. Essen ohne Verpackung, grob geschätzt).
struct FoodEditorView: View {
    var food: FoodItem?
    var prefillBarcode: String?
    var prefillName: String = ""
    var onSaved: (FoodItem) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var brand = ""
    @State private var kcal: Double?
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var serving: Double?
    @State private var isLiquid = false
    @State private var isCreatine = false
    @State private var didLoad = false

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && (kcal ?? 0) >= 0
    }

    /// Kalorien aus Makros schätzen, wenn nur die Makros bekannt sind.
    private var estimatedKcal: Double {
        (protein ?? 0) * 4 + (carbs ?? 0) * 4 + (fat ?? 0) * 9
    }

    var body: some View {
        Form {
            Section {
                TextField("Name (z. B. Spaghetti Bolognese)", text: $name)
                TextField("Marke (optional)", text: $brand)
                Toggle("Getränk (Werte pro 100 ml)", isOn: $isLiquid)
                    .tint(Theme.accentFill)
                Toggle("Creatin (zählt zur Tagesdosis)", isOn: creatineBinding)
                    .tint(Theme.accentFill)
            }
            .listRowBackground(Theme.card)

            Section {
                numberRow("Kalorien", unit: "kcal", value: $kcal, color: Theme.calories)
                numberRow("Protein", unit: "g", value: $protein, color: Theme.protein)
                numberRow("Kohlenhydrate", unit: "g", value: $carbs, color: Theme.carbs)
                numberRow("Fett", unit: "g", value: $fat, color: Theme.fat)
                if kcal == nil, estimatedKcal > 0 {
                    Button("Kalorien aus Makros übernehmen (\(Fmt.number(estimatedKcal)) kcal)") {
                        kcal = estimatedKcal.rounded()
                    }
                    .font(.subheadline.weight(.semibold))
                }
            } header: {
                Text("Nährwerte pro 100 \(isLiquid ? "ml" : "g")")
            } footer: {
                Text("Kein Etikett? Schätzen reicht – z. B. ein Teller Nudeln mit Soße ca. 150 kcal pro 100 g.")
            }
            .listRowBackground(Theme.card)

            Section {
                numberRow("Portion", unit: isLiquid ? "ml" : "g", value: $serving, color: Theme.textSecondary)
            } footer: {
                Text("Optional: typische Portion, z. B. 1 Riegel = 45 g. Dann reicht später ein Tipp.")
            }
            .listRowBackground(Theme.card)

            if let barcode = prefillBarcode ?? food?.barcode {
                Section("Barcode") {
                    Text(barcode)
                        .font(.number(15, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.card)
            }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle(food == nil ? "Neues Lebensmittel" : "Nährwerte")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Abbrechen") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Speichern") { save() }
                    .fontWeight(.bold)
                    .disabled(!isValid)
            }
        }
        .onAppear(perform: load)
    }

    /// Am Namen erkanntes Creatin ist immer an.
    private var creatineBinding: Binding<Bool> {
        Binding(
            get: { isCreatine || Creatine.looksLikeCreatine("\(name) \(brand)") },
            set: { isCreatine = $0 }
        )
    }

    private func numberRow(_ title: String, unit: String, value: Binding<Double?>, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(0...1)).locale(Fmt.locale))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.number(17, weight: .semibold))
                .frame(maxWidth: 110)
            Text(unit)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 34, alignment: .leading)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let food {
            name = food.name
            brand = food.brand
            kcal = food.kcalPer100g
            protein = food.proteinPer100g
            carbs = food.carbsPer100g
            fat = food.fatPer100g
            serving = food.servingGrams
            isLiquid = food.isLiquid
            isCreatine = food.creatineFlag
        } else {
            name = prefillName
        }
    }

    private func save() {
        let target = food ?? FoodItem(name: "", kcal: 0, protein: 0, carbs: 0, fat: 0)
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.brand = brand.trimmingCharacters(in: .whitespaces)
        target.kcalPer100g = kcal ?? estimatedKcal
        target.proteinPer100g = protein ?? 0
        target.carbsPer100g = carbs ?? 0
        target.fatPer100g = fat ?? 0
        target.servingGrams = (serving ?? 0) > 0 ? serving : nil
        target.isLiquid = isLiquid
        target.creatineFlag = isCreatine
        if let prefillBarcode { target.barcode = prefillBarcode }
        // Nur speichern, wenn das Lebensmittel schon im Speicher liegt. Neue landen beim Eintragen dort.
        if target.modelContext != nil { try? context.save() }
        Haptics.success()
        onSaved(target)
    }
}

#Preview {
    NavigationStack {
        FoodEditorView(prefillBarcode: "4012345678901") { _ in }
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
