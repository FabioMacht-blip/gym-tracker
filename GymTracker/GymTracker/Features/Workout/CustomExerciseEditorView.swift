import SwiftData
import SwiftUI

/// Eigene Übung anlegen (z. B. eine Maschine aus deinem Studio, die es in der Bibliothek nicht gibt).
struct CustomExerciseEditorView: View {
    var prefillName = ""
    var onSaved: (Exercise) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var equipment: Equipment = .machine
    @State private var primary: Set<Muscle> = []
    @State private var secondary: Set<Muscle> = []
    @State private var isTimed = false
    @State private var isCompound = false
    @State private var tip = ""
    @State private var didLoad = false

    private var isValid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && !primary.isEmpty }

    var body: some View {
        Form {
            Section {
                TextField("Name, z. B. Brustpresse Hammer Strength", text: $name)
                Picker("Gerät", selection: $equipment) {
                    ForEach(Equipment.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                Toggle("Mehrgelenkig (Grundübung)", isOn: $isCompound)
                    .tint(Theme.accentFill)
                Toggle("Zeitübung (Sekunden statt Wiederholungen)", isOn: $isTimed)
                    .tint(Theme.accentFill)
            }
            .listRowBackground(Theme.card)

            Section {
                muscleGrid(selection: $primary, other: $secondary)
            } header: {
                Text("Hauptmuskeln")
            } footer: {
                Text("Zählen voll für Körperkarte, Erholung und Sätze pro Woche.")
            }
            .listRowBackground(Theme.card)

            Section {
                muscleGrid(selection: $secondary, other: $primary)
            } header: {
                Text("Mitbeteiligt (optional)")
            } footer: {
                Text("Zählen zur Hälfte.")
            }
            .listRowBackground(Theme.card)

            Section("Hinweis zur Ausführung (optional)") {
                TextField("z. B. Sitz auf Stufe 4", text: $tip, axis: .vertical)
                    .lineLimit(1...4)
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Eigene Übung")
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
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            name = prefillName
        }
    }

    private func muscleGrid(selection: Binding<Set<Muscle>>, other: Binding<Set<Muscle>>) -> some View {
        FlowLayout(spacing: Spacing.xs + 2) {
            ForEach(Muscle.allCases) { muscle in
                let isOn = selection.wrappedValue.contains(muscle)
                Button {
                    Haptics.selection()
                    if isOn {
                        selection.wrappedValue.remove(muscle)
                    } else {
                        selection.wrappedValue.insert(muscle)
                        other.wrappedValue.remove(muscle)
                    }
                } label: {
                    Text(muscle.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isOn ? Theme.onAccent : Theme.textPrimary)
                        .padding(.horizontal, Spacing.s + 2)
                        .padding(.vertical, Spacing.xs + 2)
                        .background(Capsule().fill(isOn ? Theme.accentFill : Theme.cardRaised))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, Spacing.xs)
    }

    private func save() {
        let exercise = Exercise(key: "custom_\(UUID().uuidString.lowercased())",
                                name: name.trimmingCharacters(in: .whitespaces),
                                equipment: equipment, isCompound: isCompound,
                                instructions: tip.trimmingCharacters(in: .whitespacesAndNewlines), isCustom: true)
        exercise.isTimed = isTimed
        context.insert(exercise)
        let order = Muscle.allCases
        exercise.muscles = order.filter(primary.contains).map { ExerciseMuscle(muscle: $0, role: .primary) }
            + order.filter(secondary.contains).map { ExerciseMuscle(muscle: $0, role: .secondary) }
        try? context.save()
        Haptics.success()
        onSaved(exercise)
    }
}

#Preview {
    NavigationStack {
        CustomExerciseEditorView(prefillName: "Brustpresse") { _ in }
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
