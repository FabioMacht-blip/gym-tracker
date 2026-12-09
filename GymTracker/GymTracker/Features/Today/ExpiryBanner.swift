import SwiftData
import SwiftUI

/// Hinweis auf „Heute“, wenn die App-Signatur in ≤ 2 Tagen abläuft (kostenlose Apple-ID: 7 Tage).
struct ExpiryBanner: View {
    let expiry: Date
    @Environment(\.modelContext) private var context
    @State private var backedUp = false

    var body: some View {
        let urgency = AppExpiry.urgency(expiry: expiry, now: AppClock.now)
        let tint = urgency == .urgent ? Theme.streak : Theme.recoveryMid
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .top, spacing: Spacing.m) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(tint))
                VStack(alignment: .leading, spacing: 4) {
                    Text("App läuft \(AppExpiry.remainingText(expiry: expiry, now: AppClock.now)) ab")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Installier sie vorher mit Sideloadly neu – einfach über die bestehende App. Deine Daten bleiben erhalten.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack {
                Text(backupText)
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                Spacer()
                Button {
                    AutoBackup.run(context: context)
                    Haptics.success()
                    withAnimation(.snappy) { backedUp = true }
                } label: {
                    Label(backedUp ? "Gesichert" : "Jetzt sichern", systemImage: backedUp ? "checkmark" : "externaldrive.fill")
                }
                .buttonStyle(.chip(backedUp ? Theme.accent : Theme.textSecondary))
                .disabled(backedUp)
            }
        }
        .card()
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .strokeBorder(tint.opacity(0.6), lineWidth: 1.5)
        )
    }

    private var backupText: String {
        guard let last = AutoBackup.lastDate else { return "Noch keine automatische Sicherung" }
        let time = last.formatted(.dateTime.hour().minute().locale(Fmt.locale))
        if Calendar.gym.isDate(last, inSameDayAs: AppClock.now) { return "Letzte Sicherung: heute \(time)" }
        return "Letzte Sicherung: \(Fmt.dayMonth(last))"
    }
}
