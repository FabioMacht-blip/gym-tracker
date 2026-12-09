import Foundation

// MARK: - Stillstand erkennen (Coach-Hinweise)
//
// Wird eine Übung über mehrere Trainings nicht besser, sagt die App, woran es liegen kann und was hilft.
// Grundlage ist die Hauptkennzahl aus `ExerciseHistory` (1RM nach Epley bzw. Wiederholungen).
// Reine Logik, getestet in `PlateauDetectorTests`.

struct PlateauInsight: Identifiable, Equatable {
    enum Kind: Equatable {
        /// Seit mehreren Trainings kein neuer Bestwert.
        case stalled
        /// Die letzten Trainings deutlich unter dem Bestwert.
        case declining
    }

    let history: ExerciseHistory
    let kind: Kind
    /// Trainings seit dem letzten Bestwert.
    let sessionsSinceBest: Int
    let best: Double
    /// Durchschnitt der letzten Trainings.
    let recent: Double

    var id: String { history.key }

    var title: String {
        switch kind {
        case .stalled: "\(history.name): seit \(sessionsSinceBest) Trainings kein Fortschritt"
        case .declining: "\(history.name): Leistung sinkt"
        }
    }

    /// Konkrete nächste Schritte.
    var advice: [String] {
        switch (kind, history.kind) {
        case (.declining, _):
            return [
                "Zeichen für zu wenig Erholung: 7–9 h Schlaf und genug Kalorien/Protein prüfen.",
                "Eine leichtere Woche einlegen: gleiche Übungen mit ca. 10 % weniger Gewicht und 1 Satz weniger.",
                "Danach mit dem Gewicht vom letzten Bestwert neu starten."
            ]
        case (.stalled, .weighted):
            return [
                "Wiederholungsbereich wechseln, z. B. 6–8 statt 8–12 (oder umgekehrt) – neuer Reiz.",
                "Kleinere Steigerung: 1–1,25 kg statt 2,5 kg (Mikroscheiben oder nächste Kurzhantel).",
                "Alle 4–6 Wochen eine leichtere Woche (Deload) mit ca. 10 % weniger Gewicht."
            ]
        case (.stalled, .bodyweight):
            return [
                "Pausen kürzer halten oder einen Satz mehr machen.",
                "Schwerere Variante wählen oder Zusatzgewicht (Rucksack, Gewichtsweste).",
                "Langsamer ablassen (3 Sekunden) – mehr Spannung bei gleicher Wiederholungszahl."
            ]
        case (.stalled, .timed):
            return [
                "Haltezeit in kleinen Schritten steigern (+5 s pro Training).",
                "Schwerere Variante wählen, z. B. Beine weiter weg oder auf instabilem Untergrund."
            ]
        }
    }

    /// Kurzform für Listen.
    var shortAdvice: String { advice.first ?? "" }
}

enum PlateauDetector {
    /// Ab so vielen Trainings ohne Bestwert gilt eine Übung als festgefahren.
    static let stalledAfter = 3
    /// Nur Übungen, die zuletzt (innerhalb von 3 Wochen) trainiert wurden.
    static let activeWithinDays = 21

    static func insight(for history: ExerciseHistory, now: Date) -> PlateauInsight? {
        let metric = history.mainMetric
        // Deload-Wochen sind absichtlich leichter und zählen nicht als Stillstand.
        let days = history.days.filter { !$0.isDeload }
        guard days.count >= stalledAfter + 2,
              let last = days.last?.date,
              now.timeIntervalSince(last) <= TimeInterval(activeWithinDays) * 86_400 else { return nil }

        // Index des (ersten) Bestwerts.
        var bestIndex = 0
        for (index, day) in days.enumerated() where day.value(metric) > days[bestIndex].value(metric) {
            bestIndex = index
        }
        let best = days[bestIndex].value(metric)
        guard best > 0 else { return nil }
        let since = days.count - 1 - bestIndex
        let lastThree = days.suffix(stalledAfter).map { $0.value(metric) }
        let recent = lastThree.reduce(0, +) / Double(lastThree.count)

        if since >= stalledAfter && recent < best * 0.93 {
            return PlateauInsight(history: history, kind: .declining, sessionsSinceBest: since, best: best, recent: recent)
        }
        if since >= stalledAfter {
            return PlateauInsight(history: history, kind: .stalled, sessionsSinceBest: since, best: best, recent: recent)
        }
        return nil
    }

    /// Alle festgefahrenen Übungen, sinkende zuerst, dann die am längsten festgefahrenen.
    static func insights(_ histories: [ExerciseHistory], now: Date) -> [PlateauInsight] {
        histories.compactMap { insight(for: $0, now: now) }.sorted { lhs, rhs in
            if (lhs.kind == .declining) != (rhs.kind == .declining) { return lhs.kind == .declining }
            return lhs.sessionsSinceBest > rhs.sessionsSinceBest
        }
    }
}
