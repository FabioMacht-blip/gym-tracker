import SwiftData
import SwiftUI

/// Abschluss nach dem Training: Dauer, Volumen, Rekorde, trainierte Muskeln, XP.
struct WorkoutSummaryView: View {
    let session: WorkoutSession
    let summary: WorkoutSummary
    var onDone: () -> Void

    @State private var appeared = false
    @State private var celebrating: [Badge] = []
    @State private var shareImage: Image?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \WorkoutSession.startDate) private var sessions: [WorkoutSession]
    @Query private var profiles: [UserProfile]
    @Query private var meals: [MealEntry]
    @Query private var water: [WaterEntry]

    private var snapshot: MotivationSnapshot {
        MotivationSnapshot(now: AppClock.now, sessions: sessions, profile: profiles.first, meals: meals, water: water)
    }

    var body: some View {
        let snapshot = snapshot
        let newBadges = snapshot.earned(since: session.startDate)
        let stats = WorkoutStatsEngine.stats(for: SessionLog(session), history: SessionLog.logs(from: sessions, now: .distantFuture))
        ScrollView {
            VStack(spacing: Spacing.l) {
                VStack(spacing: Spacing.s) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 64, weight: .bold))
                        .foregroundStyle(Theme.accentFill)
                        .scaleEffect(appeared ? 1 : 0.4)
                        .opacity(appeared ? 1 : 0)
                    Text("Training geschafft!")
                        .font(.system(size: 30, weight: .heavy).italic())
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

                SessionStatsSection(stats: stats)

                progressCard(snapshot)

                if !newBadges.isEmpty {
                    NewBadgeBanner(badges: newBadges) {
                        Haptics.tap()
                        celebrating = newBadges
                    }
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

                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview("Mein Training", image: shareImage)) {
                        Label("Training teilen", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.secondary)
                }

                if session.planDayName == "Freies Training" {
                    SaveAsPlanButton(session: session)
                }

                Button {
                    Haptics.tap()
                    BadgeSeenStore.markSeen(newBadges.map(\.id))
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
        .overlay {
            if !newBadges.isEmpty || !summary.records.isEmpty {
                ConfettiView().ignoresSafeArea()
            }
        }
        .fullScreenCover(isPresented: Binding(get: { !celebrating.isEmpty }, set: { if !$0 { celebrating = [] } })) {
            BadgeCelebrationView(badges: celebrating)
        }
        .onAppear {
            renderShareImage()
            Reminders.reschedule(trainingWeekdays: profiles.first?.trainingWeekdays ?? [], streak: snapshot.streak, now: AppClock.now)
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.55).delay(0.1)) { appeared = true }
            }
        }
    }
    private func progressCard(_ snapshot: MotivationSnapshot) -> some View {
        let streak = snapshot.streak
        let challenge = snapshot.challenge
        return VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.m) {
                StreakFlame(count: streak.current, size: 24, showsCount: false)
                    .frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(streak.headline)
                        .font(.system(.headline, design: .default, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Diese Woche \(streak.thisWeekWorkouts) von \(streak.goal) Trainings")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                JokerRow(count: streak.jokers)
            }
            Divider().overlay(Theme.stroke)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack {
                    Text(challenge.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text(challenge.progressText)
                        .font(.number(14, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                ProgressBar(progress: challenge.fraction, color: Theme.accentFill, height: 6)
            }
        }
        .card()
    }

    @MainActor
    private func renderShareImage() {
        let card = WorkoutShareCard(session: session, summary: summary).frame(width: 360)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let image = renderer.uiImage { shareImage = Image(uiImage: image) }
    }
}

/// Teilbare Karte für ein Training.
struct WorkoutShareCard: View {
    let session: WorkoutSession
    let summary: WorkoutSummary

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: 2) {
                Text("TRAINING GESCHAFFT")
                    .font(.system(.caption, design: .default, weight: .heavy))
                    .tracking(1.5)
                    .foregroundStyle(Theme.onAccent.opacity(0.7))
                Text(session.planDayName.isEmpty ? "Training" : session.planDayName)
                    .font(.system(size: 30, weight: .heavy).italic())
                    .foregroundStyle(Theme.onAccent)
                Text(Fmt.weekdayDayMonth(session.startDate))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.onAccent.opacity(0.7))
            }
            HStack(spacing: Spacing.m) {
                BodyMapPair(intensity: summary.muscleIntensity, tint: Theme.onAccent)
                    .frame(height: 170)
                VStack(alignment: .leading, spacing: Spacing.m) {
                    stat(Fmt.minutes(summary.duration), "Dauer")
                    stat(Fmt.volume(summary.volume), "Volumen")
                    stat("\(summary.sets)", "Sätze")
                    if !summary.records.isEmpty {
                        stat("\(summary.records.count)", summary.records.count == 1 ? "Rekord" : "Rekorde")
                    }
                }
            }
            Text("Gym Tracker")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.onAccent.opacity(0.6))
        }
        .padding(Spacing.xl)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(RecapPalette.gradient(0)))
    }

    private func stat(_ value: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.onAccent)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.onAccent.opacity(0.7))
        }
    }
}

