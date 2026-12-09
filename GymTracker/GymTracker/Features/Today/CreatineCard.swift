import SwiftUI

/// Heute-Karte: Creatin-Tagesdosis genommen? Mit Wochenpunkten, Serie und Ein-Tipp-Eintrag.
struct CreatineCard: View {
    let status: CreatineStatus
    @Binding var dose: Double
    var productName: String?
    var onTake: () -> Void
    var onScan: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .center) {
                HStack(spacing: Spacing.s) {
                    IllustrationTile(.creatine, size: 32)
                    Text("Creatin")
                        .font(.sectionTitle)
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer()
                if status.streak >= 2 {
                    Label("\(status.streak) Tage", systemImage: "flame.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.streak)
                        .padding(.horizontal, Spacing.s)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.streak.opacity(0.15)))
                }
                Menu {
                    Picker("Tagesdosis", selection: $dose) {
                        ForEach(Creatine.doseOptions, id: \.self) { value in
                            Text("\(Fmt.weight(value)) g pro Tag").tag(value)
                        }
                    }
                    Button {
                        onScan()
                    } label: {
                        Label("Dose scannen", systemImage: "barcode.viewfinder")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Creatin-Einstellungen")
            }

            HStack(spacing: Spacing.m) {
                ZStack {
                    Circle()
                        .stroke(Theme.cardRaised, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: status.progress)
                        .stroke(Theme.accentFill, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.snappy, value: status.progress)
                    Image(systemName: status.isDoneToday ? "checkmark" : "pills.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(status.isDoneToday ? Theme.accent : Theme.textSecondary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(status.isDoneToday ? "Heute genommen" : "Heute noch offen")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(Fmt.weight(status.todayGrams)) von \(Fmt.weight(status.dose)) g")
                        .font(.number(14, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 0) {
                ForEach(status.week) { day in
                    VStack(spacing: 4) {
                        Text(Self.weekdayLetter(day.day))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Calendar.gym.isDate(day.day, inSameDayAs: AppClock.now) ? Theme.textPrimary : Theme.textTertiary)
                        Circle()
                            .fill(day.isDone ? Theme.accentFill : (day.grams > 0 ? Theme.accentFill.opacity(0.35) : Theme.cardRaised))
                            .frame(width: 22, height: 22)
                            .overlay {
                                if day.isDone {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .heavy))
                                        .foregroundStyle(Theme.onAccent)
                                }
                            }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Diese Woche an \(status.week.filter(\.isDone).count) von 7 Tagen genommen")

            if status.isDoneToday {
                Text(status.streak >= 2
                     ? "Stark – \(status.streak) Tage in Folge. Regelmäßig zählt mehr als die Uhrzeit."
                     : "Erledigt. Regelmäßig zählt mehr als die Uhrzeit.")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                Button {
                    onTake()
                } label: {
                    Label("Eingenommen · \(Fmt.weight(status.remaining > 0 ? status.remaining : status.dose)) g", systemImage: "checkmark.circle")
                }
                .buttonStyle(.primary)
                if let productName {
                    Text("Wird als „\(productName)“ eingetragen.")
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
            }
        }
        .card()
    }

    static func weekdayLetter(_ date: Date) -> String {
        let symbols = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
        return symbols[Calendar.gym.component(.weekday, from: date) - 1]
    }
}

#Preview {
    CreatineCard(
        status: CreatineTracker.status(intakes: [CreatineIntake(date: .now.addingTimeInterval(-86_400), grams: 5)], dose: 5, now: .now),
        dose: .constant(5), productName: "ESN Creatin", onTake: {}, onScan: {}
    )
    .padding()
    .preferredColorScheme(.dark)
}
