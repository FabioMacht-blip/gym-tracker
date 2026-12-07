import SwiftData
import SwiftUI

/// Vollbild-Ansicht des 3D-Körpers: drehen, zoomen, Muskel antippen.
struct BodyExplorerView: View {
    let model: ProgressViewModel
    @State private var range: BodyMapRange
    @State private var selectedMuscle: Muscle?
    @State private var detailMuscle: Muscle?
    @Environment(\.dismiss) private var dismiss

    init(model: ProgressViewModel, initialRange: BodyMapRange = .week) {
        self.model = model
        _range = State(initialValue: initialRange)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Theme.background.ignoresSafeArea()

            Body3DView(
                intensity: model.intensity(for: range),
                selected: selectedMuscle,
                allowsZoom: true
            ) { muscle in
                withAnimation(.snappy) { selectedMuscle = selectedMuscle == muscle ? nil : muscle }
            }
            .padding(.top, 70)
            .padding(.bottom, 150)
            .padding(.horizontal, Spacing.screen)

            header

            VStack(spacing: Spacing.s) {
                Spacer()
                if let muscle = selectedMuscle {
                    detail(muscle)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else {
                    Text("Ziehen zum Drehen · Zwei Finger zum Zoomen · Doppeltippen setzt zurück")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                        .multilineTextAlignment(.center)
                }
                Text(AnatomyCredits.short)
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.m)
        }
        .sheet(item: $detailMuscle) { muscle in
            NavigationStack {
                MuscleDetailView(muscle: muscle)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Fertig") { detailMuscle = nil }
                        }
                    }
            }
        }
    }

    private var header: some View {
        HStack {
            Button {
                Haptics.tap()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.bold))
                    .frame(width: 44, height: 44)
                    .background(Theme.card, in: Circle())
                    .foregroundStyle(Theme.textPrimary)
            }
            .accessibilityLabel("Schließen")
            Spacer()
            Picker("Zeitraum", selection: $range.animation(.snappy)) {
                ForEach(BodyMapRange.allCases) { range in
                    Text(range.title).tag(range)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 180)
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.s)
    }

    private func detail(_ muscle: Muscle) -> some View {
        let weekly = model.weeklySets[muscle] ?? 0
        let total = model.totalSets[muscle] ?? 0
        return HStack(spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(muscle.title)
                    .font(.system(.title3, design: .default, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("\(Fmt.number(weekly, digits: weekly == weekly.rounded() ? 0 : 1)) Sätze in 7 Tagen · \(Fmt.number(total)) gesamt")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            VStack(spacing: 0) {
                Text("\(MuscleStats.muscleLevel(totalSets: total))")
                    .font(.number(26, weight: .heavy))
                    .foregroundStyle(Theme.accent)
                Text("Level")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
            Button {
                Haptics.tap()
                detailMuscle = muscle
            } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.bold))
                    .frame(width: 44, height: 44)
                    .background(Theme.cardRaised, in: Circle())
                    .foregroundStyle(Theme.textPrimary)
            }
            .accessibilityLabel("Details zu \(muscle.title)")
        }
        .card()
    }
}

#Preview {
    BodyExplorerView(model: ProgressViewModel(now: AppClock.now, sessions: []))
        .modelContainer(DataStore.preview)
}
