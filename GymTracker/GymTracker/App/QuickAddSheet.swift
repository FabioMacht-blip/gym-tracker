import SwiftData
import SwiftUI

/// Schnell erfassen über den „+“-Knopf: Training, Wasser, Gewicht, Mahlzeit.
struct QuickAddSheet: View {
    var onStartWorkout: () -> Void
    var onScanFood: () -> Void
    var onSearchFood: () -> Void
    var onPhotoFood: () -> Void = {}
    var onMeasurements: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BodyMeasurement.date, order: .reverse) private var measurements: [BodyMeasurement]

    @State private var weight: Double = 75
    @State private var savedMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            HStack {
                Text("Schnell erfassen")
                    .font(.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                if let savedMessage {
                    Label(savedMessage, systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .transition(.opacity.combined(with: .scale))
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)], spacing: Spacing.s) {
                tile("Training starten", icon: "figure.strengthtraining.traditional", tint: Theme.accent) {
                    onStartWorkout()
                    dismiss()
                }
                tile("Essen & Getränke scannen", icon: "barcode.viewfinder", tint: Theme.carbs) {
                    onScanFood()
                    dismiss()
                }
                tile("Essen fotografieren", icon: "camera.viewfinder", tint: Theme.accent2) {
                    onPhotoFood()
                    dismiss()
                }
                tile("Essen suchen", icon: "fork.knife", tint: Theme.calories) {
                    onSearchFood()
                    dismiss()
                }
            }
            HStack(spacing: Spacing.s) {
                tile("Körpermaße", icon: "ruler.fill", tint: Theme.protein) {
                    onMeasurements()
                    dismiss()
                }
                tile("+250 ml Wasser", icon: "drop.fill", tint: Theme.water) { addWater(250) }
                tile("+500 ml Wasser", icon: "drop.fill", tint: Theme.water) { addWater(500) }
            }

            VStack(alignment: .leading, spacing: Spacing.m) {
                Label("Körpergewicht", systemImage: "scalemass.fill")
                    .font(.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                HStack(spacing: Spacing.m) {
                    stepButton("minus") { weight = max(30, weight - 0.1) }
                    Text("\(Fmt.number(weight, digits: 1)) kg")
                        .font(.number(30))
                        .foregroundStyle(Theme.textPrimary)
                        .contentTransition(.numericText(value: weight))
                        .frame(maxWidth: .infinity)
                    stepButton("plus") { weight = min(250, weight + 0.1) }
                }
                Button("Gewicht speichern") { saveWeight() }
                    .buttonStyle(.secondary)
            }
            .card()
        }
        .padding(Spacing.l)
        .screenBackground()
        .onAppear {
            if let last = measurements.first(where: { $0.weightKg != nil })?.weightKg {
                weight = last
            }
        }
    }

    private func tile(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(.subheadline, design: .default, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .padding(Spacing.m)
            .background(RoundedRectangle(cornerRadius: Radius.small + 4, style: .continuous).fill(Theme.card))
        }
        .buttonStyle(PressScaleStyle())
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

    private func addWater(_ ml: Int) {
        let entry = WaterEntry(date: AppClock.now, milliliters: ml)
        context.insert(entry)
        try? context.save()
        Haptics.success()
        showSaved("+\(ml) ml")
        undo?.recordWater(entry, in: context)
    }

    private func saveWeight() {
        context.insert(BodyMeasurement(date: AppClock.now, weightKg: (weight * 10).rounded() / 10))
        try? context.save()
        Haptics.success()
        showSaved("Gespeichert")
    }

    private func showSaved(_ text: String) {
        withAnimation(.snappy) { savedMessage = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            withAnimation(.snappy) { savedMessage = nil }
        }
    }
}
