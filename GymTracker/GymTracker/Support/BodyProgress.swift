import Foundation

// MARK: - Körperform für den 3D-Körper

/// Wie weit der 3D-Körper von der Grundform des Modells abweicht – in Metern, senkrecht zur Oberfläche.
/// Muskeln wachsen nach außen (`muscleInflate`), die Haut liegt als Fettschicht darüber (`fatInflate`).
struct BodyShape: Equatable {
    var muscleInflate: [Muscle: Double] = [:]
    /// Übrige Muskeln (ohne eigene Region), wachsen mit dem Durchschnitt.
    var otherMuscleInflate: Double = 0
    var fatInflate: Double = 0
    /// Haut/Fett als halbtransparente Hülle zeigen (nur im Körper-Verlauf).
    var showsFatLayer = true

    static let neutral = BodyShape()

    func scaled(_ factor: Double) -> BodyShape {
        BodyShape(
            muscleInflate: muscleInflate.mapValues { $0 * factor },
            otherMuscleInflate: otherMuscleInflate * factor,
            fatInflate: fatInflate * factor,
            showsFatLayer: showsFatLayer
        )
    }

    /// Kurzer Schlüssel, damit die 3D-Szene nur bei echten Änderungen neu rechnet.
    var key: String {
        let muscles = Muscle.allCases.map { muscle in
            String(Int(((muscleInflate[muscle] ?? 0) * 10_000).rounded()))
        }
        return muscles.joined(separator: ",")
            + "|" + String(Int((otherMuscleInflate * 10_000).rounded()))
            + "|" + String(Int((fatInflate * 10_000).rounded()))
            + (showsFatLayer ? "|f" : "|-")
    }
}

// MARK: - Eingaben

struct BodySample: Equatable {
    var date: Date
    var weightKg: Double?
    var bodyFatPercent: Double?
}

struct BodyProgressInput {
    var samples: [BodySample]
    var sessions: [SessionLog]
    var heightCm: Double?
    var age: Int?
    var sex: Sex
    var experience: Experience
    var now: Date
    var months: Int = 6
    var forecastMonths: Int = 3
}

// MARK: - Ergebnis

/// Ein Monat im Körper-Verlauf: Gewicht, aufgeteilt in fettfreie Masse („Magermasse“) und Fett.
struct BodyMonth: Identifiable, Equatable {
    var monthStart: Date
    var weightKg: Double
    var leanKg: Double
    var fatKg: Double
    var isWeightMeasured: Bool
    var isBodyFatMeasured: Bool
    var isForecast: Bool
    var workouts: Int
    var muscleSets: [Muscle: Double]
    /// Realistisch höchstens möglicher Zuwachs an Magermasse in diesem Monat (kg).
    var leanCapKg: Double
    /// Gemessener/abgeleiteter Zuwachs lag über dem Möglichen → Rest zählt als Fett bzw. Wasser.
    var leanLimited: Bool
    var shape: BodyShape
    /// Anteil des Monats, der schon vorbei ist (laufender Monat < 1).
    var monthFraction: Double = 1

    var id: Date { monthStart }
    var bodyFatPercent: Double { weightKg > 0 ? fatKg / weightKg * 100 : 0 }
}

struct BodyProgressReport: Equatable {
    var months: [BodyMonth]
    var heightCm: Double?
    var startEstimatedWith: StartEstimate

    enum StartEstimate: Equatable {
        case measured, deurenberg, typical
    }

    var history: [BodyMonth] { months.filter { !$0.isForecast } }
    var forecast: [BodyMonth] { months.filter(\.isForecast) }
    var first: BodyMonth? { history.first }
    var current: BodyMonth? { history.last }

    typealias Change = (weight: Double, lean: Double, fat: Double, bodyFat: Double)

    func change(to month: BodyMonth) -> Change? {
        guard let first else { return nil }
        return (
            month.weightKg - first.weightKg,
            month.leanKg - first.leanKg,
            month.fatKg - first.fatKg,
            month.bodyFatPercent - first.bodyFatPercent
        )
    }

    /// Fettfreie-Masse-Index (kg/m²); natürliche Obergrenze liegt bei etwa 25 (Männer).
    func ffmi(_ month: BodyMonth) -> Double? {
        guard let heightCm, heightCm > 0 else { return nil }
        let meters = heightCm / 100
        return month.leanKg / (meters * meters)
    }
}

// MARK: - Rechnung

/// Rechnet den Körper Monat für Monat durch – nur so viel Muskelzuwachs, wie realistisch möglich ist.
///
/// - Start-Körperfett: gemessen, sonst Deurenberg-Formel (KFA = 1,2·BMI + 0,23·Alter − 10,8·Mann − 5,4).
/// - Muskelzuwachs pro Monat höchstens (nach Alan Aragon): Anfänger 1,25 %, Fortgeschrittene 0,75 %,
///   Erfahrene 0,4 % des Körpergewichts; Frauen die Hälfte. Nur bei regelmäßigem Training (ab 3×/Woche voll).
/// - Zunehmen: was über die Grenze geht, ist Fett. Ohne Training ~25 % mager (Wasser, Organe).
/// - Abnehmen: mit Krafttraining ~10 % der Abnahme aus Magermasse, ohne ~25 %.
/// - Obergrenze FFMI 25 (Männer) bzw. 21,5 (Frauen) – mehr ist natürlich kaum erreichbar.
enum BodyProgressEngine {
    static let workoutsForFullRate = 13.0

    static func monthlyLeanRate(_ experience: Experience) -> Double {
        switch experience {
        case .beginner: 0.0125
        case .intermediate: 0.0075
        case .advanced: 0.004
        }
    }

    static func sexFactor(_ sex: Sex) -> Double {
        switch sex {
        case .male: 1
        case .female: 0.5
        case .unspecified: 0.75
        }
    }

    /// Deurenberg et al. (1991): Körperfett aus BMI, Alter und Geschlecht.
    static func deurenberg(weightKg: Double, heightCm: Double, age: Int, sex: Sex) -> Double {
        let meters = heightCm / 100
        let bmi = weightKg / (meters * meters)
        let male: Double = switch sex {
        case .male: 1
        case .female: 0
        case .unspecified: 0.5
        }
        return 1.2 * bmi + 0.23 * Double(age) - 10.8 * male - 5.4
    }

    static func typicalBodyFat(_ sex: Sex) -> Double {
        switch sex {
        case .male: 18
        case .female: 27
        case .unspecified: 22
        }
    }

    static func maxFFMI(_ sex: Sex) -> Double {
        switch sex {
        case .male: 25
        case .female: 21.5
        case .unspecified: 23
        }
    }

    // MARK: Hauptfunktion

    static func report(_ input: BodyProgressInput, calendar: Calendar = .gym) -> BodyProgressReport? {
        let monthStarts = monthStarts(count: input.months, now: input.now, calendar: calendar)
        guard let firstStart = monthStarts.first else { return nil }

        // Messungen je Monat mitteln.
        var weights: [Double?] = []
        var fats: [Double?] = []
        for start in monthStarts {
            let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
            let inMonth = input.samples.filter { $0.date >= start && $0.date < end && $0.date <= input.now }
            weights.append(average(inMonth.compactMap(\.weightKg)))
            fats.append(average(inMonth.compactMap(\.bodyFatPercent)))
        }

        // Vor dem ersten Monat gemessenes Gewicht als Anker nutzen, falls im ersten Monat nichts steht.
        if weights.first.flatMap({ $0 }) == nil,
           let before = input.samples.filter({ $0.date < firstStart && $0.weightKg != nil }).max(by: { $0.date < $1.date }) {
            weights[0] = before.weightKg
        }
        guard let firstIndex = weights.firstIndex(where: { $0 != nil }) else { return nil }
        let filled = fill(weights)
        let measuredFlags = weights.map { $0 != nil }

        let startWeight = filled[firstIndex]
        let startFat: Double
        let estimate: BodyProgressReport.StartEstimate
        if let measured = fats[firstIndex] {
            startFat = measured
            estimate = .measured
        } else if let height = input.heightCm, height > 100, let age = input.age {
            startFat = deurenberg(weightKg: startWeight, heightCm: height, age: age, sex: input.sex)
            estimate = .deurenberg
        } else {
            startFat = typicalBodyFat(input.sex)
            estimate = .typical
        }
        let startBF = min(max(startFat, 4), 50)

        let leanLimit: Double? = input.heightCm.map { height in
            maxFFMI(input.sex) * pow(height / 100, 2)
        }

        var months: [BodyMonth] = []
        var lean = startWeight * (1 - startBF / 100)
        let baseLean = lean
        var cumulativeSets: [Muscle: Double] = [:]

        for index in firstIndex..<monthStarts.count {
            let start = monthStarts[index]
            let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
            let sessions = input.sessions.filter { $0.date >= start && $0.date < end && $0.date <= input.now }
            let sets = sessions.reduce(into: [Muscle: Double]()) { result, session in
                for (muscle, count) in session.muscleSets { result[muscle, default: 0] += count }
            }
            for (muscle, count) in sets { cumulativeSets[muscle, default: 0] += count }
            let weight = filled[index]
            // Laufender Monat zählt nur anteilig (Training und möglicher Zuwachs).
            let elapsed = input.now.timeIntervalSince(start) / max(end.timeIntervalSince(start), 1)
            let fraction = min(max(elapsed, 0.1), 1)
            let adherence = min(1, Double(sessions.count) / (workoutsForFullRate * fraction))

            var cap = 0.0
            var limited = false
            if index > firstIndex, let previous = months.last {
                // Monatswerte stehen für die Monatsmitte: bis zur Mitte des vergangenen Teils ist erst
                // (0,5 + Anteil/2) Monat vergangen.
                let span = 0.5 + fraction / 2
                cap = previous.weightKg * monthlyLeanRate(input.experience) * sexFactor(input.sex) * adherence * span
                let step = leanStep(
                    previousWeight: previous.weightKg,
                    previousLean: lean,
                    weight: weight,
                    measuredBodyFat: fats[index],
                    cap: cap,
                    adherence: adherence,
                    experience: input.experience,
                    bodyFat: previous.bodyFatPercent,
                    sex: input.sex
                )
                lean += step.delta
                limited = step.limited
            }
            if let leanLimit, lean > leanLimit {
                lean = leanLimit
                limited = true
            }
            lean = min(lean, weight * 0.97)
            let fat = weight - lean
            months.append(BodyMonth(
                monthStart: start,
                weightKg: weight,
                leanKg: lean,
                fatKg: fat,
                isWeightMeasured: measuredFlags[index],
                isBodyFatMeasured: fats[index] != nil,
                isForecast: false,
                workouts: sessions.count,
                muscleSets: sets,
                leanCapKg: cap,
                leanLimited: limited,
                shape: shape(leanGain: lean - baseLean, baseLean: baseLean, fatKg: fat, weightKg: weight,
                             cumulativeSets: cumulativeSets, sex: input.sex),
                monthFraction: fraction
            ))
        }

        months += forecast(
            from: months, count: input.forecastMonths, baseLean: baseLean, cumulativeSets: cumulativeSets,
            input: input, leanLimit: leanLimit, calendar: calendar
        )
        return BodyProgressReport(months: months, heightCm: input.heightCm, startEstimatedWith: estimate)
    }

    // MARK: Ein Monat

    struct LeanStep: Equatable {
        var delta: Double
        var limited: Bool
    }

    static func leanStep(
        previousWeight: Double,
        previousLean: Double,
        weight: Double,
        measuredBodyFat: Double?,
        cap: Double,
        adherence: Double,
        experience: Experience,
        bodyFat: Double,
        sex: Sex
    ) -> LeanStep {
        let deltaWeight = weight - previousWeight
        // Mit gemessenem Körperfett: Messung nehmen, aber nur im realistischen Rahmen (Waagen schwanken stark).
        if let measuredBodyFat {
            let observed = weight * (1 - measuredBodyFat / 100) - previousLean
            let lossLimit = -max(0.3, abs(min(deltaWeight, 0)) * 0.35)
            let upper = max(cap, 0.1)
            let clamped = min(max(observed, lossLimit), upper)
            return LeanStep(delta: clamped, limited: observed > upper + 0.0001)
        }
        if deltaWeight >= 0 {
            // Rekomposition: Wer trainiert und nicht sehr schlank ist, baut auch bei gleichem Gewicht etwas auf.
            let hasFatToSpare = bodyFat > (sex == .female ? 20 : 12)
            let recomp = hasFatToSpare ? cap * (experience == .beginner ? 0.5 : 0.25) : 0
            let untrainedShare = deltaWeight * 0.25 * (1 - adherence)
            let trained = min(cap, deltaWeight + recomp)
            let delta = max(trained, untrainedShare)
            return LeanStep(delta: delta, limited: deltaWeight > cap + recomp && cap > 0 && adherence > 0)
        } else {
            let share = 0.25 - 0.15 * adherence
            return LeanStep(delta: deltaWeight * share, limited: false)
        }
    }

    // MARK: Prognose

    private static func forecast(
        from months: [BodyMonth], count: Int, baseLean: Double, cumulativeSets: [Muscle: Double],
        input: BodyProgressInput, leanLimit: Double?, calendar: Calendar
    ) -> [BodyMonth] {
        guard count > 0, let last = months.last else { return [] }
        let recent = months.suffix(3)
        let rawRate: Double = recent.count >= 2
            ? (recent.last!.weightKg - recent.first!.weightKg) / Double(recent.count - 1)
            : 0
        // Höchstens ±1 % des Körpergewichts pro Monat fortschreiben.
        let rate = min(max(rawRate, -last.weightKg * 0.01), last.weightKg * 0.01)
        // Auf volle Monate hochgerechnet (der laufende Monat ist erst teilweise vorbei).
        let perMonth = recent.map { Double($0.workouts) / $0.monthFraction }.reduce(0, +) / Double(max(recent.count, 1))
        let workouts = Int(perMonth.rounded())
        let adherence = min(1, perMonth / workoutsForFullRate)
        let monthlySets = recent.reduce(into: [Muscle: Double]()) { result, month in
            for (muscle, sets) in month.muscleSets {
                result[muscle, default: 0] += sets / month.monthFraction / Double(recent.count)
            }
        }

        var result: [BodyMonth] = []
        var previous = last
        var lean = last.leanKg
        var sets = cumulativeSets
        for step in 1...count {
            guard let start = calendar.date(byAdding: .month, value: step, to: last.monthStart) else { break }
            let weight = previous.weightKg + rate
            let cap = previous.weightKg * monthlyLeanRate(input.experience) * sexFactor(input.sex) * adherence
            let leanDelta = leanStep(
                previousWeight: previous.weightKg, previousLean: lean, weight: weight, measuredBodyFat: nil,
                cap: cap, adherence: adherence, experience: input.experience,
                bodyFat: previous.bodyFatPercent, sex: input.sex
            )
            lean += leanDelta.delta
            if let leanLimit { lean = min(lean, leanLimit) }
            lean = min(lean, weight * 0.97)
            for (muscle, count) in monthlySets { sets[muscle, default: 0] += count }
            let month = BodyMonth(
                monthStart: start, weightKg: weight, leanKg: lean, fatKg: weight - lean,
                isWeightMeasured: false, isBodyFatMeasured: false, isForecast: true,
                workouts: workouts, muscleSets: monthlySets, leanCapKg: cap, leanLimited: leanDelta.limited,
                shape: shape(leanGain: lean - baseLean, baseLean: baseLean, fatKg: weight - lean, weightKg: weight,
                             cumulativeSets: sets, sex: input.sex)
            )
            result.append(month)
            previous = month
        }
        return result
    }

    // MARK: Form

    /// Anteil der Region an der gesamten Skelettmuskulatur und ihre typische Dicke (m).
    static let regionInfo: [Muscle: (share: Double, thickness: Double)] = [
        .chest: (0.040, 0.030), .frontDelts: (0.012, 0.025), .sideDelts: (0.012, 0.025), .rearDelts: (0.010, 0.022),
        .biceps: (0.020, 0.030), .triceps: (0.030, 0.030), .forearms: (0.030, 0.022),
        .abs: (0.020, 0.012), .obliques: (0.020, 0.015), .traps: (0.040, 0.025), .lats: (0.050, 0.020),
        .lowerBack: (0.030, 0.035), .glutes: (0.080, 0.045), .quads: (0.140, 0.045), .hamstrings: (0.060, 0.040),
        .adductors: (0.050, 0.035), .calves: (0.040, 0.030)
    ]

    /// Fettmasse, auf die das Modell (BodyParts3D, schlanker Mann) ungefähr passt.
    static func referenceFatKg(weightKg: Double, sex: Sex) -> Double {
        weightKg * (sex == .female ? 0.24 : 0.15)
    }

    /// Zuwachs an Magermasse → dickere Muskeln (verteilt nach trainierten Sätzen),
    /// Fett → dickere Hautschicht (~0,5 mm pro kg Fett, gleichmäßig über ~1,9 m² Haut).
    static func shape(
        leanGain: Double, baseLean: Double, fatKg: Double, weightKg: Double,
        cumulativeSets: [Muscle: Double], sex: Sex
    ) -> BodyShape {
        // Gut die Hälfte der fettfreien Masse ist Skelettmuskel; Zuwachs durch Training vor allem Muskel.
        let skeletalBase = max(baseLean * 0.5, 1)
        let muscleGain = leanGain * 0.6
        let totalSets = cumulativeSets.values.reduce(0, +)
        var inflate: [Muscle: Double] = [:]
        var weightedSum = 0.0
        for muscle in Muscle.allCases {
            guard let info = regionInfo[muscle] else { continue }
            let share: Double
            if totalSets > 0 {
                // Mischung: trainierte Muskeln wachsen stärker, alle etwas (Gesamtzunahme, Hormone).
                share = 0.7 * (cumulativeSets[muscle] ?? 0) / totalSets + 0.3 * info.share
            } else {
                share = info.share
            }
            let regionMass = skeletalBase * info.share
            let relative = max(-0.4, min(muscleGain * share / regionMass, 0.6))
            // Muskeln wachsen v. a. im Querschnitt: Dicke ~ Wurzel aus dem Volumen.
            let thickness = info.thickness * (sqrt(1 + relative) - 1)
            inflate[muscle] = thickness
            weightedSum += thickness * info.share
        }
        let average = weightedSum / regionInfo.values.reduce(0) { $0 + $1.share }
        let fatThickness = (fatKg - referenceFatKg(weightKg: weightKg, sex: sex)) * 0.0005
        return BodyShape(
            muscleInflate: inflate,
            otherMuscleInflate: average,
            fatInflate: min(max(fatThickness, -0.004), 0.03)
        )
    }

    // MARK: Hilfen

    static func monthStarts(count: Int, now: Date, calendar: Calendar) -> [Date] {
        guard count > 0, let current = calendar.dateInterval(of: .month, for: now)?.start else { return [] }
        return (0..<count).reversed().compactMap { calendar.date(byAdding: .month, value: -$0, to: current) }
    }

    static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    /// Lücken linear füllen, am Ende fortschreiben, am Anfang mit dem ersten Wert.
    static func fill(_ values: [Double?]) -> [Double] {
        let known = values.enumerated().compactMap { index, value in value.map { (index, $0) } }
        guard let firstKnown = known.first else { return values.map { _ in 0 } }
        return values.indices.map { index in
            if let value = values[index] { return value }
            let before = known.last { $0.0 < index }
            let after = known.first { $0.0 > index }
            switch (before, after) {
            case let (b?, a?):
                let t = Double(index - b.0) / Double(a.0 - b.0)
                return b.1 + (a.1 - b.1) * t
            case let (b?, nil): return b.1
            default: return firstKnown.1
            }
        }
    }
}

extension BodyProgressInput {
    @MainActor
    static func make(profile: UserProfile?, measurements: [BodyMeasurement], sessions: [WorkoutSession], now: Date) -> BodyProgressInput {
        BodyProgressInput(
            samples: measurements.map { BodySample(date: $0.date, weightKg: $0.weightKg, bodyFatPercent: $0.bodyFatPercent) },
            sessions: SessionLog.logs(from: sessions, now: now),
            heightCm: profile?.heightCm,
            age: profile?.birthDate.map { NutritionGoals.age(birthDate: $0, now: now) },
            sex: profile?.sex ?? .unspecified,
            experience: profile?.experience ?? .beginner,
            now: now
        )
    }
}
