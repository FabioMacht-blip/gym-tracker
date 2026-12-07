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
        .floatingTabBarInset()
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
        if let sys = measurement.systolic, let dia = measurement.diastolic { parts.append("RR \(sys)/\(dia)") }
        if let pulse = measurement.restingHeartRate { parts.append("Puls \(pulse)") }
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
    @State private var systolic: Double?
    @State private var diastolic: Double?
    @State private var pulse: Double?
    @State private var didLoad = false

    private var hasAnyValue: Bool {
        [weight, bodyFat, waist, chest, arm, leg, systolic, diastolic, pulse].contains { ($0 ?? 0) > 0 }
    }

    /// Blutdruck nur mit beiden Werten speichern.
    private var pressureIncomplete: Bool {
        ((systolic ?? 0) > 0) != ((diastolic ?? 0) > 0)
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

            Section {
                row("Blutdruck oben", unit: "mmHg", value: $systolic, placeholder: "120")
                row("Blutdruck unten", unit: "mmHg", value: $diastolic, placeholder: "80")
                row("Ruhepuls", unit: "bpm", value: $pulse, placeholder: "60")
            } header: {
                Text("Herz (optional)")
            } footer: {
                Text(pressureIncomplete
                     ? "Bitte beide Blutdruck-Werte eintragen."
                     : "Morgens in Ruhe im Sitzen messen, vor Kaffee und Training. Die App bewertet die Werte im Gesundheits-Check.")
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
                    .disabled(!hasAnyValue || pressureIncomplete)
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
                .frame(width: 48, alignment: .leading)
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
        systolic = measurement.systolic.map { Double($0) }
        diastolic = measurement.diastolic.map { Double($0) }
        pulse = measurement.restingHeartRate.map { Double($0) }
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
        target.systolic = positive(systolic).map { Int($0.rounded()) }
        target.diastolic = positive(diastolic).map { Int($0.rounded()) }
        target.restingHeartRate = positive(pulse).map { Int($0.rounded()) }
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
