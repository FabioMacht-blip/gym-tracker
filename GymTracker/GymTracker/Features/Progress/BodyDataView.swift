import SwiftData
import SwiftUI

/// Gewicht und Körpermaße eintragen, ansehen, bearbeiten und löschen.
struct BodyDataView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BodyMeasurement.date, order: .reverse) private var measurements: [BodyMeasurement]

    @State private var editing: EditRequest?

    private struct EditRequest: Identifiable {
        let id = UUID()
        let measurement: BodyMeasurement?
    }

    var body: some View {
        List {
            Section {
                Button {
                    editing = EditRequest(measurement: nil)
                } label: {
                    Label("Neue Messung", systemImage: "plus.circle.fill")
                        .font(.system(.headline, design: .default, weight: .bold))
                        .foregroundStyle(Theme.accent)
                }
                .listRowBackground(Theme.card)
            }

            if measurements.isEmpty {
                Section {
                    EmptyStateView(
                        icon: "scalemass.fill",
                        title: "Noch keine Messungen",
                        message: "Trag dein Gewicht ein – am besten morgens nüchtern. Optional auch Bauchumfang, Arm & Co."
                    )
                    .listRowBackground(Color.clear)
                }
            } else {
                Section("Verlauf") {
                    ForEach(measurements) { measurement in
                        Button {
                            editing = EditRequest(measurement: measurement)
                        } label: {
                            MeasurementRow(measurement: measurement)
                        }
                        .listRowBackground(Theme.card)
                    }
                    .onDelete { offsets in
                        for index in offsets { context.delete(measurements[index]) }
                        try? context.save()
                        Haptics.tap()
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Körperdaten")
        .sheet(item: $editing) { request in
            NavigationStack {
                MeasurementEditorView(measurement: request.measurement, lastWeight: measurements.first?.weightKg)
            }
            .presentationDetents([.large])
        }
    }
}

private struct MeasurementRow: View {
    let measurement: BodyMeasurement

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(Fmt.weekdayDayMonth(measurement.date))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                if !details.isEmpty {
                    Text(details)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                }
            }
            Spacer()
            if let weight = measurement.weightKg {
                Text("\(Fmt.weight(weight)) kg")
                    .font(.number(17, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .padding(.vertical, 2)
    }

    private var details: String {
        var parts: [String] = []
        if let fat = measurement.bodyFatPercent { parts.append("KFA \(Fmt.number(fat, digits: 1)) %") }
        if let waist = measurement.waistCm { parts.append("Bauch \(Fmt.weight(waist)) cm") }
        if let chest = measurement.chestCm { parts.append("Brust \(Fmt.weight(chest)) cm") }
        if let arm = measurement.armCm { parts.append("Arm \(Fmt.weight(arm)) cm") }
        if let leg = measurement.legCm { parts.append("Bein \(Fmt.weight(leg)) cm") }
        return parts.joined(separator: " · ")
    }
}

/// Eine Messung anlegen oder ändern.
struct MeasurementEditorView: View {
    var measurement: BodyMeasurement?
    var lastWeight: Double?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var date = AppClock.now
    @State private var weight: Double?
    @State private var bodyFat: Double?
    @State private var waist: Double?
    @State private var chest: Double?
    @State private var arm: Double?
    @State private var leg: Double?
    @State private var didLoad = false

    private var hasAnyValue: Bool {
        [weight, bodyFat, waist, chest, arm, leg].contains { ($0 ?? 0) > 0 }
    }

    var body: some View {
        Form {
            Section {
                DatePicker("Datum", selection: $date, displayedComponents: [.date])
                    .environment(\.locale, Fmt.locale)
                row("Gewicht", unit: "kg", value: $weight, placeholder: lastWeight.map { Fmt.weight($0) } ?? "0")
            }
            .listRowBackground(Theme.card)

            Section {
                row("Körperfett", unit: "%", value: $bodyFat)
                row("Bauchumfang", unit: "cm", value: $waist)
                row("Brustumfang", unit: "cm", value: $chest)
                row("Oberarm", unit: "cm", value: $arm)
                row("Oberschenkel", unit: "cm", value: $leg)
            } header: {
                Text("Optional")
            } footer: {
                Text("Umfänge immer an derselben Stelle messen, z. B. Bauch auf Höhe des Bauchnabels.")
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle(measurement == nil ? "Neue Messung" : "Messung")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Abbrechen") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Speichern") { save() }
                    .fontWeight(.bold)
                    .disabled(!hasAnyValue)
            }
        }
        .onAppear(perform: load)
    }

    private func row(_ title: String, unit: String, value: Binding<Double?>, placeholder: String = "–") -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField(placeholder, value: value, format: .number.precision(.fractionLength(0...1)).locale(Fmt.locale))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.number(17, weight: .semibold))
                .frame(maxWidth: 110)
            Text(unit)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 30, alignment: .leading)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        guard let measurement else { return }
        date = measurement.date
        weight = measurement.weightKg
        bodyFat = measurement.bodyFatPercent
        waist = measurement.waistCm
        chest = measurement.chestCm
        arm = measurement.armCm
        leg = measurement.legCm
    }

    private func save() {
        let target = measurement ?? BodyMeasurement(date: date)
        if measurement == nil { context.insert(target) }
        target.date = date
        target.weightKg = positive(weight)
        target.bodyFatPercent = positive(bodyFat)
        target.waistCm = positive(waist)
        target.chestCm = positive(chest)
        target.armCm = positive(arm)
        target.legCm = positive(leg)
        try? context.save()
        Haptics.success()
        dismiss()
    }

    private func positive(_ value: Double?) -> Double? {
        guard let value, value > 0 else { return nil }
        return value
    }
}

#Preview {
    NavigationStack {
        BodyDataView()
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
