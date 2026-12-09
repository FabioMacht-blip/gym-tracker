import SwiftData
import SwiftUI

/// „Als Plan speichern“: ein absolviertes Training in „Meine Pläne“ ablegen, um es jederzeit zu wiederholen.
struct SaveAsPlanButton: View {
    let session: WorkoutSession
    @Environment(\.modelContext) private var context
    @State private var asksName = false
    @State private var name = ""
    @State private var saved: WorkoutPlan?

    var body: some View {
        VStack {
        Button {
            Haptics.tap()
            name = session.planDayName == "Freies Training" ? "" : session.planDayName
            asksName = true
        } label: {
            Label(saved == nil ? "Als Plan speichern" : "In „Meine Pläne“ gespeichert",
                  systemImage: saved == nil ? "square.and.arrow.down" : "checkmark.circle.fill")
        }
        .buttonStyle(.secondary)
        .disabled(saved != nil || session.completedSets.isEmpty)
        .alert("Als Plan speichern", isPresented: $asksName) {
            TextField("Name, z. B. Mein Push-Tag", text: $name)
            Button("Abbrechen", role: .cancel) {}
            Button("Speichern") {
                let title = name.trimmingCharacters(in: .whitespaces)
                saved = PlanLibrary.savePlan(from: session, name: title.isEmpty ? "Mein Training" : title, in: context)
                Haptics.success()
            }
        } message: {
            Text("Übungen, Sätze und Wiederholungsbereiche werden übernommen. Du findest den Plan unter Training › Meine Pläne.")
        }
        }
        .alert("Gespeichert", isPresented: Binding(get: { saved != nil && !savedAcknowledged }, set: { if !$0 { savedAcknowledged = true } })) {
            Button("Auf „Heute“ zeigen") {
                if let saved { PlanLibrary.activate(saved, in: context) }
                savedAcknowledged = true
            }
            Button("OK", role: .cancel) { savedAcknowledged = true }
        } message: {
            Text("„\(saved?.name ?? "")“ ist jetzt in deinen Plänen. Soll er dein aktiver Plan werden?")
        }
    }

    @State private var savedAcknowledged = false
}
