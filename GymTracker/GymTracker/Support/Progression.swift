import Foundation

/// Vorschlag für die nächsten Sätze einer Übung (doppelte Progression:
/// erst Wiederholungen bis zum oberen Ende, dann Gewicht erhöhen).
struct SetSuggestion: Equatable {
    var weight: Double
    var reps: Int
    /// Kurzer Hinweis für die Anzeige, z. B. „+2,5 kg – stark!“.
    var note: String
    var kind: Kind

    enum Kind: Equatable {
        case firstTime, increaseWeight, addReps, hold, deload
    }
}

enum Progression {
    struct PastSet: Equatable {
        var weight: Double
        var reps: Int
    }

    /// - Parameters:
    ///   - lastSets: erledigte Sätze der Übung aus dem letzten Training (in Reihenfolge).
    ///   - failedSessions: wie oft hintereinander das untere Ende nicht erreicht wurde.
    static func suggest(repMin: Int, repMax: Int, increment: Double, isTimed: Bool = false,
                        lastSets: [PastSet], failedSessions: Int = 0) -> SetSuggestion {
        guard let topWeight = lastSets.map(\.weight).max() else {
            return SetSuggestion(weight: 0, reps: repMin, note: increment > 0 ? "Erstes Mal – wähle ein Gewicht, das du \(repMin)–\(repMax)× sauber schaffst." : "Erstes Mal – sauber und kontrolliert.", kind: .firstTime)
        }
        let working = lastSets.filter { $0.weight == topWeight }
        let minReps = working.map(\.reps).min() ?? 0
        let unit = isTimed ? "s" : "Wdh."

        // Alle Arbeitssätze am oberen Ende → steigern.
        if working.allSatisfy({ $0.reps >= repMax }) {
            if increment > 0 {
                return SetSuggestion(weight: topWeight + increment, reps: repMin,
                                     note: "+\(Fmt.weight(increment)) kg – letztes Mal alle Sätze geschafft!", kind: .increaseWeight)
            }
            let step = isTimed ? 10 : 2
            return SetSuggestion(weight: topWeight, reps: repMax + step,
                                 note: "Ziel geschafft – heute \(repMax + step) \(unit) oder Zusatzgewicht.", kind: .addReps)
        }

        // Unteres Ende deutlich verfehlt.
        if minReps < repMin {
            if failedSessions >= 2, increment > 0, topWeight > 0 {
                let lighter = max(0, ((topWeight * 0.9) / increment).rounded() * increment)
                return SetSuggestion(weight: lighter, reps: repMax,
                                     note: "Zweimal knapp verfehlt – 10 % leichter und sauber durchziehen.", kind: .deload)
            }
            return SetSuggestion(weight: topWeight, reps: repMin, note: "Gleiches Gewicht – Ziel: \(repMin) \(unit) in jedem Satz.", kind: .hold)
        }

        // Im Bereich → eine Wiederholung mehr.
        let target = min(repMax, minReps + (isTimed ? 5 : 1))
        return SetSuggestion(weight: topWeight, reps: target, note: "Gleiches Gewicht – heute \(target) \(unit) schaffen.", kind: .addReps)
    }
}
