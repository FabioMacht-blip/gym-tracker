import SwiftUI

/// „Heute“: Vorschlag für eine leichtere Woche (Deload) bzw. Hinweis, solange sie läuft.
struct DeloadCard: View {
    enum Mode: Equatable {
        case advice(Deload.Advice)
        case active(until: Date)
    }

    let mode: Mode
    var onStart: () -> Void = {}
    var onLater: () -> Void = {}
    var onStop: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .top, spacing: Spacing.m) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.accentFill))
                VStack(alignment: .leading, spacing: 4) {
                    Overline(text: overline)
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            switch mode {
            case .advice:
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    rule("square.stack.3d.down.right", "Etwa halb so viele Sätze")
                    rule("arrow.down.circle", "Ca. 10 % weniger Gewicht")
                    rule("calendar", "7 Tage – danach geht's normal weiter")
                }
                HStack(spacing: Spacing.s) {
                    Button {
                        Haptics.success()
                        onStart()
                    } label: {
                        Label("Deload starten", systemImage: "leaf")
                    }
                    .buttonStyle(.primary)
                    Button("Später") {
                        Haptics.tap()
                        onLater()
                    }
                    .buttonStyle(.secondary)
                }
            case .active:
                HStack {
                    Text("Die Trainings sind schon angepasst.")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                    Spacer()
                    Button("Beenden") {
                        Haptics.tap()
                        onStop()
                    }
                    .buttonStyle(.chip(Theme.textSecondary))
                }
            }
        }
        .card()
    }

    private var overline: String {
        switch mode {
        case .advice: "Coach-Tipp"
        case .active: "Deload-Woche"
        }
    }

    private var title: String {
        switch mode {
        case .advice: "Zeit für eine leichtere Woche?"
        case .active(let until): "Leichte Woche bis \(Fmt.weekdayDayMonth(until.addingTimeInterval(-1)))"
        }
    }

    private var message: String {
        switch mode {
        case .advice(let advice): advice.message
        case .active: "Weniger Sätze, etwas leichter, sauber trainieren. Nicht bis zum Muskelversagen – Erholung ist diese Woche das Ziel."
        }
    }

    private func rule(_ icon: String, _ text: String) -> some View {
        Label(text, systemImage: icon)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.textPrimary)
    }
}

#Preview {
    VStack {
        DeloadCard(mode: .advice(Deload.Advice(weeks: 7, reason: .longStreak)))
        DeloadCard(mode: .active(until: Date().addingTimeInterval(5 * 86_400)))
    }
    .padding()
    .screenBackground()
    .preferredColorScheme(.dark)
}
