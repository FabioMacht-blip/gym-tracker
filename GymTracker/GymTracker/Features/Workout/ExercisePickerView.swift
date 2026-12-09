import SwiftData
import SwiftUI

/// Übung aus der Bibliothek wählen (Suche + Muskelgruppen-Filter).
struct ExercisePickerView: View {
    var onPick: (Exercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var query = ""
    @State private var group: MuscleGroup?
    @State private var showsCustom = false

    private var filtered: [Exercise] {
        let needle = FoodSearch.normalize(query)
        return exercises.filter { exercise in
            let matchesGroup = group.map { g in exercise.primaryMuscles.contains { g.muscles.contains($0) } } ?? true
            let matchesQuery = needle.isEmpty || FoodSearch.normalize(exercise.name).contains(needle)
            return matchesGroup && matchesQuery
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.m) {
                            ForEach(MuscleGroup.allCases) { item in
                                Button {
                                    Haptics.selection()
                                    withAnimation(.snappy) { group = group == item ? nil : item }
                                } label: {
                                    MuscleGroupCircle(group: item, isSelected: group == item, size: 56)
                                }
                                .buttonStyle(PressScaleStyle())
                            }
                        }
                        .padding(.vertical, Spacing.xs)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Section {
                    Button {
                        Haptics.tap()
                        showsCustom = true
                    } label: {
                        Label(query.trimmingCharacters(in: .whitespaces).isEmpty ? "Eigene Übung anlegen" : "„\(query)“ als eigene Übung anlegen",
                              systemImage: "plus.circle.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    .listRowBackground(Theme.card)
                }

                Section("\(filtered.count) Übungen") {
                    ForEach(filtered) { exercise in
                        Button {
                            Haptics.tap()
                            onPick(exercise)
                            dismiss()
                        } label: {
                            ExerciseRow(
                                name: exercise.name,
                                primary: exercise.primaryMuscles,
                                secondary: exercise.secondaryMuscles,
                                detail: "\(exercise.equipment.title) · " + exercise.primaryMuscles.map(\.title).joined(separator: ", "),
                                trailing: nil,
                                thumbnailSize: 44
                            )
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Übung suchen")
            .navigationTitle("Übung wählen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showsCustom) {
                CustomExerciseEditorView(prefillName: query.trimmingCharacters(in: .whitespaces)) { exercise in
                    showsCustom = false
                    onPick(exercise)
                    dismiss()
                }
            }
            .onAppear {
                if exercises.count < ExerciseLibrary.all.count {
                    ExerciseLibrary.seed(context)
                }
            }
        }
    }
}
