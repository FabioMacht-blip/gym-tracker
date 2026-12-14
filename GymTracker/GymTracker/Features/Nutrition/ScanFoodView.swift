import AVFoundation
import SwiftData
import SwiftUI
import VisionKit

/// Barcode scannen → Produkt lokal oder bei Open Food Facts suchen → Menge eintragen.
struct ScanFoodView: View {
    var mealType: MealType
    var day: Date
    var onDone: () -> Void

    private enum Phase: Equatable {
        case scanning
        case loading(String)
        case failed(String, String)
    }

    @Environment(\.modelContext) private var context
    @Query private var foods: [FoodItem]

    @State private var phase: Phase = .scanning
    @State private var cameraState: CameraState = .checking
    @State private var manualCode = ""
    @State private var found: FoodItem?
    @State private var editorBarcode: EditorRequest?

    private enum CameraState { case checking, ready, denied, unsupported }

    private struct EditorRequest: Identifiable {
        let barcode: String
        let name: String
        var id: String { barcode }
    }

    var body: some View {
        VStack(spacing: Spacing.l) {
            scannerArea
                .frame(maxWidth: .infinity)
                .frame(height: 320)
                .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .strokeBorder(Theme.accentFill.opacity(0.5), lineWidth: 1.5)
                )

            statusView

            manualEntry

            Spacer(minLength: 0)

            Text("Produktdaten: Open Food Facts (freie Datenbank). Gesendet wird nur der Barcode.")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(Spacing.screen)
        .screenBackground()
        .navigationTitle("Scannen")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $found) { food in
            FoodAmountView(food: food, initialMealType: mealType, day: day, onDone: onDone)
        }
        .sheet(item: $editorBarcode) { request in
            NavigationStack {
                FoodEditorView(prefillBarcode: request.barcode, prefillName: request.name) { food in
                    editorBarcode = nil
                    phase = .scanning
                    found = food
                }
            }
        }
        .task { await checkCamera() }
    }

    // MARK: Kamera

    @ViewBuilder
    private var scannerArea: some View {
        switch cameraState {
        case .ready:
            ZStack {
                BarcodeScannerRepresentable(isActive: phase == .scanning && found == nil && editorBarcode == nil) { code in
                    handle(code)
                }
                scanFrame
            }
        case .checking:
            ZStack {
                Theme.card
                ProgressView()
            }
        case .denied:
            cameraMessage(
                icon: "camera.fill",
                text: "Kein Kamerazugriff. Erlaube ihn in den Einstellungen – oder tipp den Barcode unten ein.",
                showsSettings: true
            )
        case .unsupported:
            cameraMessage(
                icon: "barcode.viewfinder",
                text: "Scannen ist auf diesem Gerät nicht möglich. Tipp die Zahl unter dem Barcode einfach unten ein.",
                showsSettings: false
            )
        }
    }

    private var scanFrame: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Theme.accentFill, style: StrokeStyle(lineWidth: 3, dash: [26, 14]))
            .frame(width: 250, height: 130)
            .allowsHitTesting(false)
    }

    private func cameraMessage(icon: String, text: String, showsSettings: Bool) -> some View {
        VStack(spacing: Spacing.m) {
            Image(systemName: icon)
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            if showsSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                Link("Einstellungen öffnen", destination: url)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.card)
    }

    @ViewBuilder
    private var statusView: some View {
        switch phase {
        case .scanning:
            Label("Halte den Barcode in den Rahmen", systemImage: "barcode.viewfinder")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
        case .loading(let code):
            HStack(spacing: Spacing.s) {
                ProgressView()
                Text("Suche \(code) …")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
            }
        case .failed(let code, let message):
            VStack(alignment: .leading, spacing: Spacing.m) {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textPrimary)
                    .symbolRenderingMode(.multicolor)
                HStack(spacing: Spacing.s) {
                    Button("Selbst anlegen") {
                        editorBarcode = EditorRequest(barcode: code, name: "")
                    }
                    .buttonStyle(.secondary)
                    Button("Nochmal") {
                        withAnimation(.snappy) { phase = .scanning }
                    }
                    .buttonStyle(SecondaryButtonStyle(tint: Theme.textSecondary))
                }
            }
            .card()
        }
    }

    private var manualEntry: some View {
        HStack(spacing: Spacing.s) {
            TextField("Barcode-Nummer eingeben", text: $manualCode)
                .keyboardType(.numberPad)
                .font(.number(17, weight: .medium))
                .padding(.horizontal, Spacing.m)
                .frame(height: Metrics.minTap)
                .background(RoundedRectangle(cornerRadius: Radius.button, style: .continuous).fill(Theme.card))
            Button {
                handle(manualCode)
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: Metrics.minTap, height: Metrics.minTap)
            }
            .buttonStyle(PrimaryButtonStyle())
            .frame(width: Metrics.minTap)
            .disabled(manualCode.filter(\.isNumber).count < 6)
        }
    }

    // MARK: Ablauf

    @MainActor
    private func checkCamera() async {
        guard DataScannerViewController.isSupported else {
            cameraState = .unsupported
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraState = .ready
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            cameraState = granted ? .ready : .denied
        default:
            cameraState = .denied
        }
    }

    @MainActor
    private func handle(_ raw: String) {
        let code = raw.filter(\.isNumber)
        guard !code.isEmpty, phase == .scanning || isFailed else { return }
        Haptics.success()

        // Schon einmal gescannt? Dann ohne Internet.
        if let local = foods.first(where: { $0.barcode == code }) {
            phase = .scanning
            found = local
            if !local.isLiquid, !local.isCreatine {
                // Früher gescannt, aber nicht als Getränk erkannt? Im Hintergrund nachsehen (ältere Versionen
                // kannten nur die Mengenangabe).
                Task { @MainActor in
                    if let product = try? await OpenFoodFacts.lookup(barcode: code), product.isLiquid {
                        local.isLiquid = true
                        try? context.save()
                    }
                }
            }
            return
        }

        withAnimation(.snappy) { phase = .loading(code) }
        Task { @MainActor in
            do {
                let product = try await OpenFoodFacts.lookup(barcode: code)
                if product.hasNutrition {
                    let item = FoodItem(name: product.name, kcal: product.kcal, protein: product.protein, carbs: product.carbs, fat: product.fat)
                    item.brand = product.brand
                    item.barcode = product.barcode
                    item.isLiquid = product.isLiquid
                    item.servingGrams = product.servingGrams
                    phase = .scanning
                    found = item
                } else if Creatine.looksLikeCreatine("\(product.name) \(product.brand)") {
                    // Creatin hat meist keine Nährwerte in der Datenbank – braucht es auch nicht.
                    let item = FoodItem(name: product.name, kcal: 0, protein: 0, carbs: 0, fat: 0)
                    item.brand = product.brand
                    item.barcode = product.barcode
                    item.creatineFlag = true
                    item.servingGrams = product.servingGrams.flatMap { $0 > 0 && $0 <= 20 ? $0 : nil } ?? Creatine.dose()
                    phase = .scanning
                    found = item
                } else {
                    // Produkt bekannt, aber ohne Nährwerte → Name übernehmen, Werte selbst eintragen.
                    phase = .failed(code, "„\(product.name)“ hat keine Nährwerte in der Datenbank.")
                    editorBarcode = EditorRequest(barcode: code, name: product.name)
                }
            } catch {
                Haptics.tap()
                let message = (error as? LocalizedError)?.errorDescription ?? "Unbekannter Fehler."
                withAnimation(.snappy) { phase = .failed(code, message) }
            }
        }
    }

    private var isFailed: Bool {
        if case .failed = phase { return true }
        return false
    }
}

// MARK: - VisionKit

/// Live-Kamera mit Barcode-Erkennung (EAN-13, EAN-8, UPC-E). Funktioniert ab iPhone XS.
struct BarcodeScannerRepresentable: UIViewControllerRepresentable {
    var isActive: Bool
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: false,
            isHighlightingEnabled: true
        )
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
        context.coordinator.isActive = isActive
        if isActive, !controller.isScanning {
            try? controller.startScanning()
        } else if !isActive, controller.isScanning {
            controller.stopScanning()
        }
    }

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Void
        var isActive = true

        init(onCode: @escaping (String) -> Void) {
            self.onCode = onCode
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard isActive else { return }
            for item in addedItems {
                if case .barcode(let barcode) = item, let value = barcode.payloadStringValue, !value.isEmpty {
                    isActive = false
                    onCode(value)
                    return
                }
            }
        }
    }
}
