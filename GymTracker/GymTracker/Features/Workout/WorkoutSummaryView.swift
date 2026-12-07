import SwiftUI

/// Abschluss nach dem Training: Dauer, Volumen, Rekorde, trainierte Muskeln, XP.
struct WorkoutSummaryView: View {
    let session: WorkoutSession
    let summary: WorkoutSummary
    var onDone: () -> Void

    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                VStack(spacing: Spacing.s) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 64, weight: .bold))
                        .foregroundStyle(Theme.accentFill)
                        .shadow(color: Theme.accentFill.opacity(0.6), radius: 16)
                        .scaleEffect(appeared ? 1 : 0.4)
                        .opacity(appeared ? 1 : 0)
                    Text("Training geschafft!")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text(session.planDayName)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.top, Spacing.xl)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)], spacing: Spacing.s) {
                    StatTile(icon: "clock.fill", title: "Dauer", value: Fmt.minutes(summary.duration), tint: Theme.water)
                    StatTile(icon: "scalemass.fill", title: "Volumen", value: Fmt.volume(summary.volume), tint: Theme.accent)
                    StatTile(icon: "checkmark.circle.fill", title: "Sätze", value: "\(summary.sets)", tint: Theme.protein)
                    StatTile(icon: "star.fill", title: "XP verdient", value: "+\(summary.xp)", tint: Theme.gold)
                }

                if !summary.records.isEmpty {
                    VStack(alignment: .leading, spacing: Spacing.m) {
                        SectionHeader(title: summary.records.count == 1 ? "Neuer Rekord" : "\(summary.records.count) neue Rekorde")
                        ForEach(summary.records) { record in
                            RecordCard(exercise: record.exerciseName, oldValue: record.oldText, newValue: record.newText)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: Spacing.m) {
                    SectionHeader(title: "Trainierte Muskeln")
                    Body3DView(intensity: summary.muscleIntensity, selected: nil, autoRotate: true)
                        .frame(height: 340)
                        .frame(maxWidth: .infinity)
                }
                .card()

                Button {
                    Haptics.tap()
                    onDone()
                } label: {
                    Label("Fertig", systemImage: "checkmark")
                }
                .buttonStyle(.primary)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .screenBackground()
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.55).delay(0.1)) { appeared = true }
            }
        }
    }
}
