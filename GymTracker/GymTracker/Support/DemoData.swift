import Foundation
import SwiftData

/// Aktuelle Zeit der App. Im Demo-Modus (Screenshots, Previews) fest auf Donnerstag 10:15
/// der laufenden Woche, damit die Bilder immer einen Trainingstag zeigen.
enum AppClock {
    static var now: Date {
        DemoData.isEnabled ? demoNow : Date()
    }

    private static let demoNow: Date = {
        let calendar = Calendar.gym
        let monday = calendar.startOfWeek(for: Date())
        let thursday = calendar.date(byAdding: .day, value: 3, to: monday) ?? Date()
        return calendar.date(bySettingHour: 10, minute: 15, second: 0, of: thursday) ?? thursday
    }()
}

enum DemoData {
    /// Start mit Launch-Argument `-demoData` (nur Simulator-Screenshots) oder in SwiftUI-Previews.
    static let isEnabled: Bool = {
        let info = ProcessInfo.processInfo
        return info.arguments.contains("-demoData") || info.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }()

    @MainActor
    static func seed(into context: ModelContext) {
        let calendar = Calendar.gym
        let now = AppClock.now

        // Profil
        let profile = UserProfile()
        profile.name = "Alex"
        profile.heightCm = 182
        profile.birthDate = calendar.date(byAdding: .year, value: -28, to: now)
        profile.sex = .male
        profile.goal = .muscleGain
        profile.calorieGoal = 2750
        profile.proteinGoal = 160
        profile.carbsGoal = 330
        profile.fatGoal = 80
        profile.waterGoalMl = 3000
        profile.weeklyWorkoutGoal = 4
        profile.hasCompletedOnboarding = true
        profile.trainingWeekdays = [1, 2, 4, 5]
        profile.experience = .intermediate
        context.insert(profile)

        // Übungen
        let library = ExerciseLibrary.seed(context)
        func exercise(_ key: String, _ name: String, _ equipment: Equipment, compound: Bool = true,
                      primary: [Muscle], secondary: [Muscle] = []) -> Exercise {
            if let existing = library[key] { return existing }
            let item = Exercise(key: key, name: name, equipment: equipment, isCompound: compound)
            context.insert(item)
            item.muscles = primary.map { ExerciseMuscle(muscle: $0, role: .primary) }
                + secondary.map { ExerciseMuscle(muscle: $0, role: .secondary) }
            return item
        }

        let bench = exercise("bench_press", "Bankdrücken", .barbell, primary: [.chest], secondary: [.frontDelts, .triceps])
        let row = exercise("cable_row", "Rudern am Kabel", .cable, primary: [.lats, .traps], secondary: [.biceps, .rearDelts])
        let ohp = exercise("db_shoulder_press", "Schulterdrücken Kurzhantel", .dumbbell, primary: [.frontDelts], secondary: [.sideDelts, .triceps])
        let pulldown = exercise("lat_pulldown", "Latzug", .cable, primary: [.lats], secondary: [.biceps])
        let lateral = exercise("lateral_raise", "Seitheben", .dumbbell, compound: false, primary: [.sideDelts])
        let pushdown = exercise("triceps_pushdown", "Trizeps am Kabel", .cable, compound: false, primary: [.triceps])
        let squat = exercise("squat", "Kniebeuge", .barbell, primary: [.quads, .glutes], secondary: [.adductors, .lowerBack])
        let rdl = exercise("romanian_deadlift", "Rumänisches Kreuzheben", .barbell, primary: [.hamstrings, .glutes], secondary: [.lowerBack])
        let legPress = exercise("leg_press", "Beinpresse", .machine, primary: [.quads], secondary: [.glutes])
        let legCurl = exercise("leg_curl", "Beinbeuger", .machine, compound: false, primary: [.hamstrings])
        let calfRaise = exercise("calf_raise", "Wadenheben", .machine, compound: false, primary: [.calves])
        let incline = exercise("incline_db_press", "Schrägbankdrücken Kurzhantel", .dumbbell, primary: [.chest], secondary: [.frontDelts, .triceps])
        let pullup = exercise("pull_up", "Klimmzüge", .bodyweight, primary: [.lats], secondary: [.biceps, .rearDelts])
        let curl = exercise("biceps_curl", "Bizepscurls", .dumbbell, compound: false, primary: [.biceps], secondary: [.forearms])
        let facePull = exercise("face_pull", "Face Pulls", .cable, compound: false, primary: [.rearDelts], secondary: [.traps])

        // Plan
        let plan = WorkoutPlan(name: "Ober-/Unterkörper", isActive: true)
        context.insert(plan)
        func day(_ name: String, _ weekdays: [Int], _ order: Int, _ items: [(Exercise, Int, Int, Int, Int)]) -> PlanDay {
            let planDay = PlanDay(name: name, weekdays: weekdays, order: order)
            planDay.exercises = items.enumerated().map { index, item in
                PlannedExercise(exercise: item.0, targetSets: item.1, repMin: item.2, repMax: item.3, restSeconds: item.4, order: index)
            }
            return planDay
        }
        plan.days = [
            day("Oberkörper A", [1], 0, [(bench, 3, 6, 8, 150), (row, 3, 8, 10, 120), (ohp, 3, 8, 10, 120), (pulldown, 3, 8, 12, 120), (lateral, 3, 12, 15, 60), (pushdown, 2, 10, 12, 60)]),
            day("Unterkörper A", [2], 1, [(squat, 3, 6, 8, 150), (rdl, 3, 8, 10, 120), (legPress, 3, 10, 12, 120), (legCurl, 3, 10, 12, 90), (calfRaise, 3, 12, 15, 60)]),
            day("Oberkörper B", [4], 2, [(incline, 3, 8, 10, 120), (pullup, 3, 6, 10, 120), (curl, 3, 10, 12, 60), (facePull, 2, 12, 15, 60), (lateral, 3, 12, 15, 60)]),
            day("Unterkörper B", [5], 3, [(rdl, 3, 5, 5, 180), (legPress, 3, 8, 10, 90), (legCurl, 3, 10, 12, 90), (calfRaise, 3, 12, 15, 60)])
        ]

        // Eigener, gespeicherter Plan (flexible Tage, nicht aktiv) für „Meine Pläne“
        let ownPlan = WorkoutPlan(name: "Push Pull Beine")
        ownPlan.createdAt = calendar.date(byAdding: .day, value: -20, to: now) ?? now
        context.insert(ownPlan)
        ownPlan.days = [
            day("Push", [], 0, [(bench, 4, 6, 8, 150), (incline, 3, 8, 10, 120), (ohp, 3, 8, 10, 120), (lateral, 3, 12, 15, 60), (pushdown, 3, 10, 12, 60)]),
            day("Pull", [], 1, [(pullup, 4, 6, 10, 120), (row, 3, 8, 10, 120), (pulldown, 3, 10, 12, 90), (facePull, 3, 12, 15, 60), (curl, 3, 10, 12, 60)]),
            day("Beine", [], 2, [(squat, 4, 6, 8, 150), (rdl, 3, 8, 10, 120), (legPress, 3, 10, 12, 120), (legCurl, 3, 10, 12, 90), (calfRaise, 4, 12, 15, 60)])
        ]

        // Trainings: diese Woche Mo + Di, davor 26 Wochen Verlauf
        // (KW −12 nur 2 Trainings → ein Joker rettet die Serie; freitags oft früh morgens; ein Rekordtag).
        let monday = calendar.startOfWeek(for: now)
        var sessionDays: [(date: Date, day: PlanDay, weeksAgo: Int)] = []
        let days = plan.sortedDays
        for weekOffset in stride(from: 26, through: 1, by: -1) {
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: -weekOffset, to: monday) else { continue }
            let planned = weekOffset == 12 ? Array(days.prefix(2)) : days
            for planDay in planned {
                if let date = calendar.date(byAdding: .day, value: (planDay.weekdays.first ?? 1) - 1, to: weekStart) {
                    sessionDays.append((date, planDay, weekOffset))
                }
            }
        }
        sessionDays.append((monday, days[0], 0))
        if let tuesday = calendar.date(byAdding: .day, value: 1, to: monday) {
            sessionDays.append((tuesday, days[1], 0))
        }

        for (index, entry) in sessionDays.enumerated() {
            let isFriday = calendar.isoWeekday(of: entry.date) == 5
            let early = isFriday && entry.weeksAgo <= 8 && entry.weeksAgo > 0
            let start = calendar.date(bySettingHour: early ? 6 : 18, minute: early ? 40 : 5, second: 0, of: entry.date) ?? entry.date
            let session = WorkoutSession(startDate: start, planDayName: entry.day.name)
            let minutes = entry.weeksAgo == 5 && index % 4 == 0 ? 95 : entry.day.estimatedMinutes
            session.endDate = start.addingTimeInterval(TimeInterval(minutes * 60))
            session.averageHeartRate = 118 + Double(index % 7)
            session.maxHeartRate = 162 + Double(index % 9)
            session.activeCalories = 320 + Double(index * 7 % 90)
            context.insert(session)
            let recordDay = entry.weeksAgo == 3 && index % 4 == 0
            var sets: [SetEntry] = []
            for (order, planned) in entry.day.sortedExercises.enumerated() {
                // Fortschritt mit Plateaus und schwächeren Tagen (nicht jede Woche ein Rekord).
                let wave: [Double] = [0, -1.5, 0.5, -2, 1, -0.5]
                let progress = Double(26 - entry.weeksAgo) * 0.4 + wave[(entry.weeksAgo + order) % wave.count]
                let base = max(baseWeight(for: planned.exercise?.key ?? "") - 6 + progress, 0)
                for number in 1...planned.targetSets {
                    let set = SetEntry(exercise: planned.exercise, setNumber: number, weightKg: base, reps: planned.repMax - (number - 1))
                    set.isDone = true
                    set.completedAt = start
                    set.exerciseOrder = order
                    set.targetRepMin = planned.repMin
                    set.targetRepMax = planned.repMax
                    set.restSeconds = planned.restSeconds
                    if number == 1 && ((order == 0 && index % 2 == 1) || (recordDay && order < 3)) {
                        set.isPersonalRecord = true
                    }
                    sets.append(set)
                }
            }
            session.sets = sets
        }

        // Ernährung heute
        FoodCatalog.seedIfNeeded(context)
        let catalog = (try? context.fetch(FetchDescriptor<FoodItem>())) ?? []
        func food(_ name: String) -> FoodItem {
            if let item = catalog.first(where: { $0.name == name }) { return item }
            let item = FoodItem(name: name, kcal: 100, protein: 10, carbs: 10, fat: 2)
            context.insert(item)
            return item
        }
        let oats = food("Haferflocken")
        let chicken = food("Hähnchenbrust (gebraten)")
        let rice = food("Reis (gekocht)")
        let skyr = food("Skyr")
        let banana = food("Banane")
        oats.isFavorite = true
        skyr.isFavorite = true
        let protein = FoodItem(name: "Proteinriegel Cookie", kcal: 360, protein: 33, carbs: 30, fat: 11)
        protein.brand = "Beispielmarke"
        protein.barcode = "4000000000000"
        protein.servingGrams = 45
        protein.isFavorite = true
        context.insert(protein)
        for item in [oats, skyr, banana, chicken, rice] { item.lastUsed = now }
        let today = calendar.startOfDay(for: now)
        func at(_ hour: Int) -> Date { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) ?? today }
        context.insert(MealEntry(date: at(7), mealType: .breakfast, food: oats, grams: 90))
        context.insert(MealEntry(date: at(7), mealType: .breakfast, food: skyr, grams: 250))
        context.insert(MealEntry(date: at(7), mealType: .breakfast, food: banana, grams: 120))
        context.insert(MealEntry(date: at(9), mealType: .snack, food: chicken, grams: 200))
        context.insert(MealEntry(date: at(9), mealType: .snack, food: rice, grams: 250))
        for hour in [7, 8, 9, 10] {
            context.insert(WaterEntry(date: at(hour), milliliters: 375))
        }
        // Tage 10–84: wechselnde Mengen, manche Tage nicht erfasst (für den Ernährungs-Rückblick)
        let variation: [Double] = [1.0, 0.85, 1.1, 0.95, 0.7, 1.05, 0.9]
        for dayOffset in 10...84 where dayOffset % 6 != 0 {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: today),
                  let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) else { continue }
            let factor = variation[dayOffset % variation.count]
            context.insert(MealEntry(date: noon, mealType: .lunch, food: chicken, grams: 260 * factor))
            context.insert(MealEntry(date: noon, mealType: .lunch, food: rice, grams: 320 * factor))
            context.insert(MealEntry(date: noon, mealType: .breakfast, food: skyr, grams: 400 * factor))
            context.insert(MealEntry(date: noon, mealType: .breakfast, food: oats, grams: 110))
            if dayOffset % 2 == 0 {
                context.insert(MealEntry(date: noon, mealType: .snack, food: protein, grams: 45))
            }
            context.insert(WaterEntry(date: noon, milliliters: Int(2600 * factor)))
        }
        // Die letzten 9 Tage: Protein- und Wasserziel erreicht (für Serien-Abzeichen und Trends)
        for dayOffset in 1...9 {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: today),
                  let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) else { continue }
            context.insert(MealEntry(date: noon, mealType: .lunch, food: chicken, grams: 300))
            context.insert(MealEntry(date: noon, mealType: .lunch, food: rice, grams: 300))
            context.insert(MealEntry(date: noon, mealType: .breakfast, food: skyr, grams: 500))
            context.insert(MealEntry(date: noon, mealType: .breakfast, food: oats, grams: 120))
            context.insert(MealEntry(date: noon, mealType: .snack, food: protein, grams: 90))
            context.insert(WaterEntry(date: noon, milliliters: 3000))
        }
        // Gespeicherte Mahlzeiten und eine Übungsnotiz (v1.6)
        let breakfastTemplate = MealTemplate(name: "Proteinfrühstück", mealType: .breakfast, createdAt: now.addingTimeInterval(-20 * 86_400))
        context.insert(breakfastTemplate)
        breakfastTemplate.items = [
            MealTemplateItem(food: oats, grams: 90, order: 0),
            MealTemplateItem(food: skyr, grams: 250, order: 1),
            MealTemplateItem(food: banana, grams: 120, order: 2)
        ]
        let lunchTemplate = MealTemplate(name: "Hähnchen mit Reis", mealType: .lunch, createdAt: now.addingTimeInterval(-15 * 86_400))
        context.insert(lunchTemplate)
        lunchTemplate.items = [
            MealTemplateItem(food: chicken, grams: 250, order: 0),
            MealTemplateItem(food: rice, grams: 300, order: 1)
        ]
        bench.userNote = "Griff: Zeigefinger am Ring · Schulterblätter zusammen"
        incline.userNote = "Bank auf Stufe 3 · Kurzhanteln am Ständer rechts"

        // Creatin: 12 Tage in Folge 5 g, heute noch offen
        let creatine = FoodItem(name: "Creatin Monohydrat", kcal: 0, protein: 0, carbs: 0, fat: 0)
        creatine.brand = "Beispielmarke"
        creatine.creatineFlag = true
        creatine.servingGrams = 5
        creatine.lastUsed = calendar.date(byAdding: .day, value: -1, to: now)
        context.insert(creatine)
        for dayOffset in 1...12 {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: today),
                  let morning = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day) else { continue }
            context.insert(MealEntry(date: morning, mealType: .breakfast, food: creatine, grams: 5))
        }

        // Körper: alle 3 Tage gewogen (26 Wochen, leichter Aufbau mit Tagesschwankungen), monatlich Umfänge
        let wiggle: [Double] = [0.0, 0.4, -0.3, 0.6, -0.5, 0.2, -0.1, 0.5, -0.4, 0.3]
        for (step, dayOffset) in stride(from: 0, through: 180, by: 3).enumerated() {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let trend = 78.4 - Double(dayOffset) * 0.022
            let measurement = BodyMeasurement(date: date, weightKg: dayOffset == 0 ? 78.4 : trend + wiggle[step % wiggle.count])
            if dayOffset % 30 == 0 {
                let months = Double(dayOffset / 30)
                measurement.waistCm = 82.5 - months * 0.2
                measurement.armCm = 37.5 - months * 0.25
                measurement.chestCm = 103 - months * 0.4
                measurement.systolic = 126 - Int(months)
                measurement.diastolic = 81 - Int(months) / 2
                measurement.restingHeartRate = 58 + Int(months)
            }
            context.insert(measurement)
        }

        // Apple Health (per Kurzbefehl): 21 Tage Schritte, Schlaf, Ruhepuls, HRV, Kalorien
        let steps = [9840, 7210, 11_420, 6380, 8920, 12_650, 5480, 10_230, 8760, 7940]
        let sleep = [7.4, 6.6, 7.9, 7.1, 8.2, 6.2, 7.6, 7.3, 8.0, 6.9]
        for offset in 0..<21 {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: now)) else { continue }
            let entry = HealthDay(day: day)
            // Heute erst bis zum Vormittag gelaufen.
            entry.steps = offset == 0 ? 3_120 : steps[offset % steps.count]
            entry.activeKcal = offset == 0 ? 140 : Double(steps[offset % steps.count]) * 0.052
            entry.restingKcal = offset == 0 ? 760 : 1_810
            entry.sleepHours = sleep[offset % sleep.count]
            entry.restingHeartRate = Double(56 + offset % 4)
            entry.hrv = Double(62 - offset % 5 * 3)
            entry.updatedAt = day.addingTimeInterval(offset == 0 ? 7.5 * 3600 : 21.5 * 3600)
            context.insert(entry)
        }
        UserDefaults.standard.set(calendar.startOfDay(for: now).addingTimeInterval(7.5 * 3600), forKey: HealthImport.lastImportKey)
        UserDefaults.standard.set("Übertragen: Schritte, Aktive kcal, Ruheenergie, Ruhepuls, HRV, Schlaf.", forKey: HealthImport.lastMessageKey)

        // Motivation
        let weekStreak = Streak(type: .week)
        weekStreak.current = 6
        weekStreak.best = 6
        context.insert(weekStreak)
        for type in StreakType.allCases where type != .week {
            let streak = Streak(type: type)
            streak.current = type == .protein ? 4 : 2
            context.insert(streak)
        }
        context.insert(XPEvent(date: monday, source: .workout, points: 2300))

        try? context.save()
    }

    private static func baseWeight(for key: String) -> Double {
        switch key {
        case "bench_press": 70
        case "squat": 90
        case "romanian_deadlift": 85
        case "leg_press": 160
        case "cable_row": 60
        case "lat_pulldown": 60
        case "db_shoulder_press": 22
        case "incline_db_press": 26
        case "leg_curl": 45
        case "calf_raise": 80
        case "pull_up": 0
        case "biceps_curl": 14
        case "lateral_raise": 10
        case "face_pull": 20
        case "triceps_pushdown": 25
        default: 20
        }
    }
}

/// Steuerung für automatische Simulator-Screenshots (nur über Launch-Argumente).
enum ScreenshotMode {
    static let scrollToBottom = UserDefaults.standard.bool(forKey: "scrollToBottom")
}
