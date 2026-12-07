import Charts
import SwiftData
import SwiftUI
import UIKit

/// Apple Health: empfangene Werte + Anleitung für den Kurzbefehl (Health-Brücke, `HealthImport`).
struct HealthDataView: View {
    @Query(sort: \HealthDay.day, order: .reverse) private var days: [HealthDay]
    @Environment(\.openURL) private var openURL
    @State private var showsGuide = false
    @State private var copied = false

    private var summary: HealthSummary { HealthSummary.make(Array(days), now: AppClock.now) }

    var body: some View {
        let summary = summary
        ScrollView {
            VStack(spacing: Spacing.l) {
                statusCard(summary)
                if let latest = summary.latest {
                    valuesCard(latest, summary: summary)
                    chartsCard
                }
                guideCard(expanded: days.isEmpty || showsGuide)
                Text("Die Werte gehen nur vom Kurzbefehl auf deinem iPhone in die App – nichts wird ins Internet geschickt.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Spacing.xs)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.bottom, Spacing.xl)
        }
        .defaultScrollAnchor(ScreenshotMode.scrollToBottom ? .bottom : .top)
        .screenBackground()
        .floatingTabBarInset()
        .navigationTitle("Apple Health")
    }

    // MARK: Status

    private func statusCard(_ summary: HealthSummary) -> some View {
        let connected = HealthImport.lastImport != nil || summary.latest != nil
        return VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(spacing: Spacing.m) {
                Image(systemName: connected ? "heart.text.square.fill" : "heart.slash")
                    .font(.system(size: 30, weight: .bold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(connected ? "Verbunden" : "Noch nicht verbunden")
                        .font(.heroTitle)
                    Text(lastImportText)
                        .font(.subheadline.weight(.semibold))
                        .opacity(0.7)
                }
            }
            if let message = HealthImport.lastMessage {
                Text(message)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !connected {
                Text("Mit kostenloser Apple-ID darf die App Health nicht direkt lesen. Ein Kurzbefehl holt die Werte und schickt sie hierher – einmal einrichten, dann läuft es automatisch.")
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                Haptics.tap()
                if let url = URL(string: "shortcuts://") { openURL(url) }
            } label: {
                Label("Kurzbefehle öffnen", systemImage: "square.2.layers.3d")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .padding(.top, Spacing.xs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .highlightCard()
    }

    private var lastImportText: String {
        guard let date = HealthImport.lastImport else { return "Noch keine Daten empfangen" }
        return "Zuletzt: \(ActivityLog.dayName(date, now: AppClock.now)) um \(ActivityLog.time(date))"
    }

    // MARK: Werte

    private func valuesCard(_ latest: HealthDay, summary: HealthSummary) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: Calendar.gym.isDate(latest.day, inSameDayAs: AppClock.now) ? "Heute" : "Zuletzt (\(Fmt.dayMonth(latest.day)))")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: Spacing.s), GridItem(.flexible(), spacing: Spacing.s)], spacing: Spacing.s) {
                StatTile(icon: "figure.walk", title: "Schritte", value: latest.steps.map { Fmt.number(Double($0)) } ?? "–", tint: Theme.accent, surface: Theme.mint)
                StatTile(icon: "bed.double.fill", title: "Schlaf", value: latest.sleepHours.map(Self.hours) ?? "–", tint: Theme.accent2, surface: Theme.lavender)
                StatTile(icon: "heart.fill", title: "Ruhepuls", value: latest.restingHeartRate.map { "\(Fmt.number($0)) bpm" } ?? "–", tint: Theme.calories)
                StatTile(icon: "waveform.path.ecg", title: "HRV", value: latest.hrv.map { "\(Fmt.number($0)) ms" } ?? "–", tint: Theme.protein)
                StatTile(icon: "flame.fill", title: "Aktive kcal", value: latest.activeKcal.map { Fmt.number($0) } ?? "–", tint: Theme.streak)
                StatTile(icon: "bolt.heart.fill", title: "Ruheenergie", value: latest.restingKcal.map { Fmt.number($0) } ?? "–", tint: Theme.carbs)
            }
            HStack(spacing: Spacing.l) {
                if let steps = summary.stepsAverage {
                    average("Ø Schritte (7 T.)", Fmt.number(steps))
                }
                if let sleep = summary.sleepAverage {
                    average("Ø Schlaf", Self.hours(sleep))
                }
                if let hrv = summary.hrvAverage {
                    average("Ø HRV", "\(Fmt.number(hrv)) ms")
                }
            }
        }
        .card()
    }

    private func average(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.number(17, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    static func hours(_ value: Double) -> String {
        let minutes = Int((value * 60).rounded())
        return "\(minutes / 60) h \(String(format: "%02d", minutes % 60))"
    }

    // MARK: Diagramme

    private var chartsCard: some View {
        let start = Calendar.gym.date(byAdding: .day, value: -13, to: Calendar.gym.startOfDay(for: AppClock.now)) ?? AppClock.now
        let recent = days.filter { $0.day >= start }.sorted { $0.day < $1.day }
        return VStack(alignment: .leading, spacing: Spacing.m) {
            SectionHeader(title: "Letzte 14 Tage")
            if recent.contains(where: { $0.steps != nil }) {
                Overline(text: "Schritte")
                Chart {
                    RuleMark(y: .value("Ziel", 8000))
                        .foregroundStyle(Theme.textTertiary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    ForEach(recent.filter { $0.steps != nil }) { day in
                        BarMark(x: .value("Tag", day.day, unit: .day), y: .value("Schritte", day.steps ?? 0))
                            .foregroundStyle(Theme.accentFill)
                            .cornerRadius(4)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 2)) { _ in
                        AxisValueLabel(format: .dateTime.day().locale(Fmt.locale))
                    }
                }
                .frame(height: 130)
            }
            if recent.contains(where: { $0.sleepHours != nil }) {
                Overline(text: "Schlaf (h)")
                Chart {
                    ForEach([7.0, 9.0], id: \.self) { hours in
                        RuleMark(y: .value("Empfehlung", hours))
                            .foregroundStyle(Theme.textTertiary)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    ForEach(recent.filter { $0.sleepHours != nil }) { day in
                        BarMark(x: .value("Tag", day.day, unit: .day), y: .value("Stunden", day.sleepHours ?? 0))
                            .foregroundStyle(Theme.lavender)
                            .cornerRadius(4)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 2)) { _ in
                        AxisValueLabel(format: .dateTime.day().locale(Fmt.locale))
                    }
                }
                .frame(height: 130)
                Text("Gestrichelt: Ziel 8.000 Schritte bzw. empfohlene 7–9 Stunden Schlaf.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .card()
    }

    // MARK: Anleitung

    private func guideCard(expanded: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Button {
                Haptics.selection()
                withAnimation(.snappy) { showsGuide.toggle() }
            } label: {
                HStack {
                    Text("So richtest du es ein")
                        .font(.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    if !days.isEmpty {
                        Image(systemName: expanded ? "chevron.up" : "chevron.down")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Overline(text: "Teil 1 · Kurzbefehl anlegen (ca. 10 min)")
                step(1, "Öffne die App **Kurzbefehle** → **+** und nenne den Kurzbefehl „Health → Gym Tracker“.")
                step(2, "Aktion **Health-Stichproben suchen** → Typ **Schritte**, Filter **Startdatum ist heute**, **Gruppieren nach: Tag**.")
                step(3, "Genauso (ohne Gruppieren, Startdatum **in den letzten 1 Tagen**): **Ruheherzfrequenz**, **Herzfrequenzvariabilität**. Mit **Gruppieren nach Tag**: **Aktive Energie**. Falls du eine Waage/ein Messgerät hast: **Gewicht**, **Körperfettanteil**, **Blutdruck (systolisch/diastolisch)**.")
                step(4, "Schlaf: **Health-Stichproben suchen** → **Schlafanalyse**, Startdatum **in den letzten 1 Tagen**, Filter **Wert ist nicht „Im Bett“** und **nicht „Wach“**. Danach **Details von Health-Stichproben abrufen** → **Dauer**.")
                step(5, "Aktion **Gesundheitsdaten an Gym Tracker senden** hinzufügen (in der Suche „Gym Tracker“ eingeben). Auf den Pfeil tippen und in jedes Feld die passende Variable setzen.")
                step(6, "Einmal ▶︎ ausführen. iOS fragt, ob Kurzbefehle Health lesen darf → **Alle erlauben**. Die Meldung „Übertragen: …“ zeigt, was angekommen ist.")
                Overline(text: "Teil 2 · Automatisch jeden Tag")
                step(7, "Kurzbefehle → **Automation** → **+** → **Tageszeit** → z. B. **07:30, täglich** → **Sofort ausführen** → deinen Kurzbefehl wählen.")
                step(8, "Eine zweite Automation um **21:30** holt die Schritte und Kalorien des ganzen Tages. Werte desselben Tages werden einfach aktualisiert.")
                tipsSection
            }
        }
        .card()
    }

    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Overline(text: "Falls etwas klemmt")
            bullet("Die Aktion taucht nicht auf? Gym Tracker einmal öffnen und das iPhone neu starten.")
            bullet("Health-Zugriff später ändern: Einstellungen → Health → Datenzugriff & Geräte → Kurzbefehle.")
            bullet("Alternative ohne App-Aktion: **URL öffnen** mit dem Link unten (Variablen statt der Platzhalter einsetzen). Dabei öffnet sich die App kurz.")
            Text(Self.linkTemplate)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Theme.textSecondary)
                .padding(Spacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.cardRaised))
                .textSelection(.enabled)
            Button {
                UIPasteboard.general.string = Self.linkTemplate
                Haptics.success()
                copied = true
            } label: {
                Label(copied ? "Kopiert" : "Link kopieren", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .buttonStyle(.secondary)
        }
    }

    static let linkTemplate = "gymtracker://health?schritte=SCHRITTE&aktiv=KCAL&ruhepuls=PULS&hrv=HRV&schlaf=DAUER&gewicht=KG&kfa=PROZENT&sys=OBEN&dia=UNTEN"

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
            Text("\(number)")
                .font(.number(14, weight: .heavy))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Theme.mint))
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func bullet(_ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Circle().fill(Theme.accent).frame(width: 5, height: 5)
            Text(text)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    NavigationStack { HealthDataView() }
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
