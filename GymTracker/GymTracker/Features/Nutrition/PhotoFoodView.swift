import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Foto statt tippen: Nährwerttabelle lesen oder Essen erkennen – sonst nachfragen, was es ist.
/// Alles läuft auf dem Gerät (`FoodPhotoAnalyzer`).
struct PhotoFoodView: View {
    /// Lebensmittel gewählt → Menge eintragen (mit vorgeschlagener Menge).
    var onChoose: (FoodItem, Double?) -> Void
    /// Unbekannt → selbst anlegen.
    var onCreate: (String) -> Void
    /// Restaurant-Gericht gewählt → schätzen mit Portion und Spanne.
    var onDish: ((RestaurantDish) -> Void)?
    /// Liste aller Restaurant-Gerichte öffnen.
    var onEatingOut: (() -> Void)?

    @Query(sort: \FoodItem.name) private var foods: [FoodItem]

    @State private var image: UIImage?
    @State private var result: FoodPhotoResult?
    @State private var isAnalyzing = false
    @State private var showsCamera = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var question = ""
    @State private var didLoadDemo = false

    // Bearbeitbare Werte der erkannten Nährwerttabelle (pro 100 g/ml).
    @State private var labelName = ""
    @State private var labelKcal: Double?
    @State private var labelProtein: Double?
    @State private var labelCarbs: Double?
    @State private var labelFat: Double?
    @State private var labelServing: Double?
    @State private var labelLiquid = false

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                if let image {
                    preview(image)
                } else {
                    startCard
                }
                if isAnalyzing {
                    HStack(spacing: Spacing.m) {
                        ProgressView()
                        Text("Erkenne, was auf dem Foto ist …")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .card()
                } else if let result {
                    if result.label != nil {
                        labelCard
                    }
                    if !result.guesses.isEmpty {
                        guessesCard(result.guesses)
                    }
                    if result.label == nil, onDish != nil {
                        restaurantCard(result.guesses)
                    }
                    askCard(result)
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.l)
        }
        .screenBackground()
        .navigationTitle("Foto")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker { picked in
                Task { await analyze(picked) }
            }
            .ignoresSafeArea()
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let picked = UIImage(data: data) {
                    await analyze(picked)
                }
                pickerItem = nil
            }
        }
        .task {
            // Screenshot-Modus: Beispiel-Etikett statt Kamera.
            guard !didLoadDemo, UserDefaults.standard.string(forKey: "initialTab") == "foto" else { return }
            didLoadDemo = true
            await analyze(SampleLabel.image())
        }
    }

    // MARK: Start

    private var startCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Image(systemName: "camera.viewfinder")
                .font(.system(size: 34, weight: .bold))
            Text("Foto statt tippen")
                .font(.heroTitle)
            Text("Fotografier die **Nährwerttabelle** – das ist am genauesten. Oder einfach dein **Essen**: Die App schätzt, was es ist, und fragt nach, wenn sie unsicher ist.")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            photoButtons
            Label("Die Erkennung läuft nur auf deinem iPhone, kein Foto verlässt das Gerät.", systemImage: "lock.fill")
                .font(.caption.weight(.semibold))
                .opacity(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .highlightCard()
    }

    private var photoButtons: some View {
        VStack(spacing: Spacing.s) {
            if cameraAvailable {
                Button {
                    Haptics.tap()
                    showsCamera = true
                } label: {
                    Label("Foto aufnehmen", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
            }
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Label("Aus Fotos wählen", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
        }
    }

    private func preview(_ image: UIImage) -> some View {
        VStack(spacing: Spacing.s) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: 220)
                .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                .accessibilityLabel("Dein Foto")
            HStack(spacing: Spacing.s) {
                if cameraAvailable {
                    Button {
                        Haptics.tap()
                        showsCamera = true
                    } label: {
                        Label("Neues Foto", systemImage: "camera.fill")
                    }
                    .buttonStyle(.secondary)
                }
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Anderes Foto", systemImage: "photo")
                }
                .buttonStyle(SecondaryButtonStyle(tint: Theme.textSecondary))
            }
        }
    }

    // MARK: Nährwerttabelle

    private var labelCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack {
                Label("Nährwerttabelle erkannt", systemImage: "checkmark.seal.fill")
                    .font(.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
            }
            Text("Bitte kurz prüfen – Werte pro 100 \(labelLiquid ? "ml" : "g"). Tippe zum Korrigieren.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
            TextField("Wie heißt das Produkt?", text: $labelName)
                .font(.body.weight(.semibold))
                .padding(Spacing.m)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.cardRaised))
            VStack(spacing: Spacing.s) {
                valueRow("Kalorien", unit: "kcal", value: $labelKcal, color: Theme.calories)
                valueRow("Protein", unit: "g", value: $labelProtein, color: Theme.protein)
                valueRow("Kohlenhydrate", unit: "g", value: $labelCarbs, color: Theme.carbs)
                valueRow("Fett", unit: "g", value: $labelFat, color: Theme.fat)
                valueRow("Portion", unit: labelLiquid ? "ml" : "g", value: $labelServing, color: Theme.textSecondary)
            }
            Toggle("Getränk (pro 100 ml)", isOn: $labelLiquid)
                .tint(Theme.accentFill)
                .font(.subheadline.weight(.semibold))
            if result?.label?.kcalFromMacros == true {
                Text("Kalorien standen nicht lesbar drauf – aus den Makros berechnet.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
            Button {
                Haptics.tap()
                onChoose(labelFood(), labelServing)
            } label: {
                Label("Weiter zur Menge", systemImage: "arrow.right")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .disabled(labelName.trimmingCharacters(in: .whitespaces).isEmpty || labelKcal == nil)
            if labelName.trimmingCharacters(in: .whitespaces).isEmpty {
                Text("Gib dem Produkt noch einen Namen, dann findest du es beim nächsten Mal in der Suche.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .card()
    }

    private func valueRow(_ title: String, unit: String, value: Binding<Double?>, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            TextField("–", value: value, format: .number.precision(.fractionLength(0...1)).locale(Fmt.locale))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.number(17, weight: .semibold))
                .frame(maxWidth: 90)
            Text(unit)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 34, alignment: .leading)
        }
    }

    private func labelFood() -> FoodItem {
        let name = labelName.trimmingCharacters(in: .whitespaces)
        let food = FoodItem(
            name: name,
            kcal: labelKcal ?? 0,
            protein: labelProtein ?? 0,
            carbs: labelCarbs ?? 0,
            fat: labelFat ?? 0
        )
        food.isLiquid = labelLiquid
        food.servingGrams = (labelServing ?? 0) > 0 ? labelServing : nil
        food.isCustom = true
        return food
    }

    // MARK: Vorschläge

    private func guessesCard(_ guesses: [FoodGuess]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Sieht aus wie …")
            ForEach(guesses) { guess in
                Button {
                    Haptics.tap()
                    onChoose(resolve(guess), guess.serving)
                } label: {
                    HStack(spacing: Spacing.m) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(guess.name)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text("ca. \(Fmt.number(guess.serving)) \(guess.isLiquid ? "ml" : "g") · \(Fmt.number(guess.portionKcal)) kcal · P \(Fmt.number(guess.protein * guess.serving / 100)) g")
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Text("\(Int((guess.confidence * 100).rounded())) %")
                            .font(.number(14, weight: .bold))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, Spacing.s)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(guess.confidence >= 0.5 ? Theme.mint : Theme.lavender))
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(Spacing.m)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.cardRaised))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
            }
            Label("Die Menge lässt sich auf einem Foto nur schätzen – im nächsten Schritt bitte prüfen.", systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    /// Fotos von Restaurant-Essen werden oft falsch erkannt – hier die passenden Gerichte mit Spanne.
    private func restaurantCard(_ guesses: [FoodGuess]) -> some View {
        var related: [RestaurantDish] = []
        for guess in guesses {
            for dish in EatingOut.related(toPhotoGuess: guess.name) where !related.contains(dish) {
                related.append(dish)
            }
        }
        let shown = Array(related.prefix(4))
        return VStack(alignment: .leading, spacing: Spacing.s) {
            SectionHeader(title: "Im Restaurant gegessen?")
            Text(shown.isEmpty
                 ? "Bei Restaurant-Essen sieht die Kamera nicht, was drin ist. Wähle das Gericht aus der Liste – mit ehrlicher Spanne."
                 : "Passende Restaurant-Gerichte mit Durchschnittswerten:")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(shown) { dish in
                Button {
                    Haptics.tap()
                    onDish?(dish)
                } label: {
                    DishRow(dish: dish)
                }
                .buttonStyle(.plain)
            }
            Button {
                Haptics.tap()
                onEatingOut?()
            } label: {
                Label("Alle Restaurant-Gerichte", systemImage: "fork.knife")
            }
            .buttonStyle(SecondaryButtonStyle(tint: Theme.accent))
        }
        .card()
    }

    /// Vorhandenes Lebensmittel gleichen Namens nehmen, sonst ein neues mit den Schätzwerten anlegen.
    private func resolve(_ guess: FoodGuess) -> FoodItem {
        if let existing = foods.first(where: { $0.name == guess.name }) { return existing }
        let food = FoodItem(name: guess.name, kcal: guess.kcal, protein: guess.protein, carbs: guess.carbs, fat: guess.fat)
        food.servingGrams = guess.serving
        food.isLiquid = guess.isLiquid
        food.isCustom = true
        return food
    }

    // MARK: Nachfragen

    private func askCard(_ result: FoodPhotoResult) -> some View {
        let trimmed = question.trimmingCharacters(in: .whitespaces)
        let matches = trimmed.isEmpty ? [] : Array(FoodSearch.results(foods, query: trimmed).prefix(6))
        let title: String = if result.label != nil {
            "Doch etwas anderes?"
        } else if result.guesses.isEmpty {
            result.seesFood ? "Lecker – aber was genau ist das?" : "Ich erkenne es nicht sicher. Was ist das?"
        } else {
            "Nichts davon? Was ist es?"
        }
        return VStack(alignment: .leading, spacing: Spacing.m) {
            Text(title)
                .font(.cardTitle)
                .foregroundStyle(Theme.textPrimary)
            HStack(spacing: Spacing.s) {
                Image(systemName: "questionmark.bubble.fill")
                    .foregroundStyle(Theme.accent)
                TextField("z. B. Spaghetti Bolognese", text: $question)
                    .submitLabel(.search)
            }
            .padding(Spacing.m)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.cardRaised))
            if !matches.isEmpty {
                ForEach(matches) { food in
                    Button {
                        Haptics.tap()
                        onChoose(food, nil)
                    } label: {
                        FoodRow(food: food)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            if !trimmed.isEmpty {
                Button {
                    Haptics.tap()
                    onCreate(trimmed)
                } label: {
                    Label("„\(trimmed)“ neu anlegen (Werte schätzen)", systemImage: "square.and.pencil")
                }
                .buttonStyle(.secondary)
            }
        }
        .card()
    }

    // MARK: Erkennung

    @MainActor
    private func analyze(_ picked: UIImage) async {
        Haptics.tap()
        withAnimation(.snappy) {
            image = picked
            result = nil
            isAnalyzing = true
        }
        let found = await FoodPhotoAnalyzer.analyze(picked)
        if let label = found.label {
            labelName = found.productName ?? ""
            labelKcal = label.kcal
            labelProtein = label.protein
            labelCarbs = label.carbs
            labelFat = label.fat
            labelServing = label.servingGrams ?? 100
            labelLiquid = label.isLiquid
        }
        if found.label == nil, found.guesses.isEmpty, let name = found.productName {
            question = name
        }
        withAnimation(.snappy) {
            result = found
            isAnalyzing = false
        }
        if found.label != nil || !found.guesses.isEmpty { Haptics.success() }
    }
}

/// Systemkamera (Foto aufnehmen).
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImage(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

#Preview {
    NavigationStack {
        PhotoFoodView(onChoose: { _, _ in }, onCreate: { _ in })
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
