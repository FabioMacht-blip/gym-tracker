import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Dateiformat

/// Komplette Sicherung aller Nutzerdaten als JSON (lesbar, unabhängig vom SwiftData-Schema).
/// Übungen werden über ihren `key` verknüpft, Lebensmittel über eine Datei-interne `id`.
struct BackupFile: Codable, Equatable {
    static let formatID = "de.gymtracker.backup"
    static let currentVersion = 1

    var format: String = BackupFile.formatID
    var version: Int = BackupFile.currentVersion
    var createdAt: Date
    var appVersion: String
    var profile: Profile?
    var measurements: [Measurement] = []
    /// Nur eigene Übungen – die Bibliothek liefert die App selbst mit.
    var exercises: [ExerciseItem] = []
    var plans: [Plan] = []
    var sessions: [Session] = []
    var foods: [Food] = []
    var meals: [Meal] = []
    var water: [Water] = []
    var muscleProgress: [MuscleProgressItem] = []
    var xpEvents: [XP] = []
    var seenBadges: [String] = []
    var healthDays: [HealthDayItem]?
    /// Notizen zu Übungen (Schlüssel → Text), seit v1.6.
    var exerciseNotes: [String: String]?
    /// Gespeicherte Mahlzeiten, seit v1.6.
    var mealTemplates: [SavedMeal]?

    struct SavedMeal: Codable, Equatable {
        var name: String
        var mealType: String
        var createdAt: Date
        var lastUsed: Date?
        var items: [TemplateFood]
    }

    struct TemplateFood: Codable, Equatable {
        var foodID: Int
        var grams: Double
    }

    struct Profile: Codable, Equatable {
        var name: String
        var birthDate: Date?
        var heightCm: Double?
        var sex: String
        var goal: String
        var activity: String
        var calorieGoal: Int
        var proteinGoal: Int
        var carbsGoal: Int
        var fatGoal: Int
        var waterGoalMl: Int
        var weeklyWorkoutGoal: Int
        var hasCompletedOnboarding: Bool
        var experience: String
        var trainingSetup: String
        var sessionMinutes: Int
        var trainingWeekdays: [Int]
        var createdAt: Date
    }

    struct Measurement: Codable, Equatable {
        var date: Date
        var weightKg: Double?
        var bodyFatPercent: Double?
        var chestCm: Double?
        var armCm: Double?
        var waistCm: Double?
        var legCm: Double?
        // Seit v1.1 (fehlen in älteren Sicherungen → nil)
        var systolic: Int?
        var diastolic: Int?
        var restingHeartRate: Int?
        // Seit v1.3: "health" = aus Apple Health übernommen
        var source: String?
    }

    /// Tageswerte aus Apple Health (seit v1.3, fehlen in älteren Sicherungen).
    struct HealthDayItem: Codable, Equatable {
        var day: Date
        var steps: Int?
        var activeKcal: Double?
        var restingKcal: Double?
        var restingHeartRate: Double?
        var hrv: Double?
        var sleepHours: Double?
    }

    struct ExerciseItem: Codable, Equatable {
        var key: String
        var name: String
        var equipment: String
        var instructions: String
        var isCompound: Bool
        var isTimed: Bool
        var muscles: [MuscleRef]
    }

    struct MuscleRef: Codable, Equatable {
        var muscle: String
        var role: String
    }

    struct Plan: Codable, Equatable {
        var name: String
        var isActive: Bool
        var createdAt: Date
        var days: [Day]
    }

    struct Day: Codable, Equatable {
        var name: String
        var weekdays: [Int]
        var order: Int
        var exercises: [Planned]
    }

    struct Planned: Codable, Equatable {
        var exerciseKey: String
        var targetSets: Int
        var repMin: Int
        var repMax: Int
        var restSeconds: Int
        var order: Int
    }

    struct Session: Codable, Equatable {
        var startDate: Date
        var endDate: Date?
        var planDayName: String
        var note: String
        var healthWorkoutID: String?
        var averageHeartRate: Double?
        var maxHeartRate: Double?
        var activeCalories: Double?
        var sets: [SetItem]
        /// Deload-Training (seit v1.6).
        var isDeload: Bool?
    }

    struct SetItem: Codable, Equatable {
        var exerciseKey: String?
        var setNumber: Int
        var weightKg: Double
        var reps: Int
        var rpe: Double?
        var note: String
        var isDone: Bool
        var isPersonalRecord: Bool
        var completedAt: Date?
        var exerciseOrder: Int
        var targetRepMin: Int
        var targetRepMax: Int
        var restSeconds: Int
    }

    struct Food: Codable, Equatable {
        var id: Int
        var name: String
        var brand: String
        var kcal: Double
        var protein: Double
        var carbs: Double
        var fat: Double
        var isFavorite: Bool
        var lastUsed: Date?
        var barcode: String?
        var isLiquid: Bool
        var servingGrams: Double?
        var isCustom: Bool
        var drinkMode: String
        /// Zählt für die Creatin-Tagesdosis (seit v1.4, fehlt in älteren Sicherungen).
        var isCreatine: Bool?
    }

    struct Meal: Codable, Equatable {
        var date: Date
        var mealType: String
        var foodID: Int?
        var grams: Double
    }

    struct Water: Codable, Equatable {
        var date: Date
        var milliliters: Int
    }

    struct MuscleProgressItem: Codable, Equatable {
        var muscle: String
        var cumulativeSets: Double
        var cumulativeVolume: Double
        var unlockedAt: Date?
    }

    struct XP: Codable, Equatable {
        var date: Date
        var source: String
        var points: Int
    }

    /// Kurzfassung für die Rückfrage vor dem Wiederherstellen.
    var summary: String {
        let finished = sessions.filter { $0.endDate != nil }.count
        var parts = ["\(finished) Trainings", "\(meals.count) Mahlzeiten", "\(water.count) × Wasser"]
        if !measurements.isEmpty { parts.append("\(measurements.count) Körpermessungen") }
        if !plans.isEmpty { parts.append("\(plans.count) Pläne") }
        return parts.joined(separator: ", ")
    }

    var isEmpty: Bool {
        sessions.isEmpty && meals.isEmpty && water.isEmpty && measurements.isEmpty && plans.isEmpty
    }
}

enum BackupError: LocalizedError {
    case notABackup
    case newerVersion(Int)

    var errorDescription: String? {
        switch self {
        case .notABackup:
            "Die Datei ist keine Gym-Tracker-Sicherung."
        case .newerVersion(let version):
            "Die Sicherung stammt aus einer neueren App-Version (Format \(version)). Bitte zuerst die App aktualisieren."
        }
    }
}

// MARK: - Sichern & Wiederherstellen

enum Backup {
    static func encode(_ file: BackupFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .millisecondsSince1970
        return try encoder.encode(file)
    }

    static func decode(_ data: Data) throws -> BackupFile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let file: BackupFile
        do {
            file = try decoder.decode(BackupFile.self, from: data)
        } catch {
            throw BackupError.notABackup
        }
        guard file.format == BackupFile.formatID else { throw BackupError.notABackup }
        guard file.version <= BackupFile.currentVersion else { throw BackupError.newerVersion(file.version) }
        return file
    }

    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    /// Liest alle Nutzerdaten aus dem Speicher.
    @MainActor
    static func make(from context: ModelContext, now: Date = AppClock.now, defaults: UserDefaults = .standard) throws -> BackupFile {
        var file = BackupFile(createdAt: now, appVersion: appVersion)

        if let profile = try context.fetch(FetchDescriptor<UserProfile>()).first {
            file.profile = BackupFile.Profile(
                name: profile.name,
                birthDate: profile.birthDate,
                heightCm: profile.heightCm,
                sex: profile.sexRaw,
                goal: profile.goalRaw,
                activity: profile.activityRaw,
                calorieGoal: profile.calorieGoal,
                proteinGoal: profile.proteinGoal,
                carbsGoal: profile.carbsGoal,
                fatGoal: profile.fatGoal,
                waterGoalMl: profile.waterGoalMl,
                weeklyWorkoutGoal: profile.weeklyWorkoutGoal,
                hasCompletedOnboarding: profile.hasCompletedOnboarding,
                experience: profile.experienceRaw,
                trainingSetup: profile.trainingSetupRaw,
                sessionMinutes: profile.sessionMinutes,
                trainingWeekdays: profile.trainingWeekdays,
                createdAt: profile.createdAt
            )
        }

        file.measurements = try context.fetch(FetchDescriptor<BodyMeasurement>(sortBy: [SortDescriptor(\.date)])).map { m in
            BackupFile.Measurement(
                date: m.date, weightKg: m.weightKg, bodyFatPercent: m.bodyFatPercent,
                chestCm: m.chestCm, armCm: m.armCm, waistCm: m.waistCm, legCm: m.legCm,
                systolic: m.systolic, diastolic: m.diastolic, restingHeartRate: m.restingHeartRate,
                source: m.sourceRaw.isEmpty ? nil : m.sourceRaw
            )
        }

        file.healthDays = try context.fetch(FetchDescriptor<HealthDay>(sortBy: [SortDescriptor(\.day)])).map { d in
            BackupFile.HealthDayItem(
                day: d.day, steps: d.steps, activeKcal: d.activeKcal, restingKcal: d.restingKcal,
                restingHeartRate: d.restingHeartRate, hrv: d.hrv, sleepHours: d.sleepHours
            )
        }

        file.exercises = try context.fetch(FetchDescriptor<Exercise>()).filter { $0.isCustom }.map { exercise in
            BackupFile.ExerciseItem(
                key: exercise.key,
                name: exercise.name,
                equipment: exercise.equipmentRaw,
                instructions: exercise.instructions,
                isCompound: exercise.isCompound,
                isTimed: exercise.isTimed,
                muscles: (exercise.muscles ?? []).map { BackupFile.MuscleRef(muscle: $0.muscleRaw, role: $0.roleRaw) }
            )
        }

        file.plans = try context.fetch(FetchDescriptor<WorkoutPlan>(sortBy: [SortDescriptor(\.createdAt)])).map { plan in
            BackupFile.Plan(
                name: plan.name,
                isActive: plan.isActive,
                createdAt: plan.createdAt,
                days: plan.sortedDays.map { day in
                    BackupFile.Day(
                        name: day.name,
                        weekdays: day.weekdays,
                        order: day.order,
                        exercises: day.sortedExercises.compactMap { planned in
                            guard let key = planned.exercise?.key else { return nil }
                            return BackupFile.Planned(
                                exerciseKey: key,
                                targetSets: planned.targetSets,
                                repMin: planned.repMin,
                                repMax: planned.repMax,
                                restSeconds: planned.restSeconds,
                                order: planned.order
                            )
                        }
                    )
                }
            )
        }

        file.sessions = try context.fetch(FetchDescriptor<WorkoutSession>(sortBy: [SortDescriptor(\.startDate)])).map { session in
            let sets = (session.sets ?? []).sorted { ($0.exerciseOrder, $0.setNumber) < ($1.exerciseOrder, $1.setNumber) }
            return BackupFile.Session(
                startDate: session.startDate,
                endDate: session.endDate,
                planDayName: session.planDayName,
                note: session.note,
                healthWorkoutID: session.healthWorkoutID,
                averageHeartRate: session.averageHeartRate,
                maxHeartRate: session.maxHeartRate,
                activeCalories: session.activeCalories,
                sets: sets.map { set in
                    BackupFile.SetItem(
                        exerciseKey: set.exercise?.key,
                        setNumber: set.setNumber,
                        weightKg: set.weightKg,
                        reps: set.reps,
                        rpe: set.rpe,
                        note: set.note,
                        isDone: set.isDone,
                        isPersonalRecord: set.isPersonalRecord,
                        completedAt: set.completedAt,
                        exerciseOrder: set.exerciseOrder,
                        targetRepMin: set.targetRepMin,
                        targetRepMax: set.targetRepMax,
                        restSeconds: set.restSeconds
                    )
                },
                isDeload: session.isDeload ? true : nil
            )
        }

        let notes = try context.fetch(FetchDescriptor<Exercise>()).filter { !$0.userNote.isEmpty && !$0.key.isEmpty }
        file.exerciseNotes = notes.isEmpty ? nil : Dictionary(notes.map { ($0.key, $0.userNote) }, uniquingKeysWith: { first, _ in first })

        // Lebensmittel: alle eigenen/gescannten + mitgelieferte, die benutzt oder Favorit sind.
        let meals = try context.fetch(FetchDescriptor<MealEntry>(sortBy: [SortDescriptor(\.date)]))
        let templates = try context.fetch(FetchDescriptor<MealTemplate>(sortBy: [SortDescriptor(\.createdAt)]))
        let usedIDs = Set(meals.compactMap { $0.food?.persistentModelID })
            .union(templates.flatMap { $0.sortedItems.compactMap { $0.food?.persistentModelID } })
        let foods = try context.fetch(FetchDescriptor<FoodItem>()).filter { food in
            food.isCustom || food.isFavorite || food.lastUsed != nil || !food.drinkModeRaw.isEmpty
                || usedIDs.contains(food.persistentModelID)
        }
        var foodIndex: [PersistentIdentifier: Int] = [:]
        for (index, food) in foods.enumerated() {
            foodIndex[food.persistentModelID] = index
            file.foods.append(BackupFile.Food(
                id: index,
                name: food.name,
                brand: food.brand,
                kcal: food.kcalPer100g,
                protein: food.proteinPer100g,
                carbs: food.carbsPer100g,
                fat: food.fatPer100g,
                isFavorite: food.isFavorite,
                lastUsed: food.lastUsed,
                barcode: food.barcode,
                isLiquid: food.isLiquid,
                servingGrams: food.servingGrams,
                isCustom: food.isCustom,
                drinkMode: food.drinkModeRaw,
                isCreatine: food.creatineFlag ? true : nil
            ))
        }
        file.meals = meals.map { meal in
            BackupFile.Meal(
                date: meal.date,
                mealType: meal.mealTypeRaw,
                foodID: meal.food.flatMap { foodIndex[$0.persistentModelID] },
                grams: meal.grams
            )
        }

        let templateItems = templates.map { template in
            BackupFile.SavedMeal(
                name: template.name,
                mealType: template.mealTypeRaw,
                createdAt: template.createdAt,
                lastUsed: template.lastUsed,
                items: template.sortedItems.compactMap { item in
                    guard let id = item.food.flatMap({ foodIndex[$0.persistentModelID] }) else { return nil }
                    return BackupFile.TemplateFood(foodID: id, grams: item.grams)
                }
            )
        }
        file.mealTemplates = templateItems.isEmpty ? nil : templateItems

        file.water = try context.fetch(FetchDescriptor<WaterEntry>(sortBy: [SortDescriptor(\.date)])).map {
            BackupFile.Water(date: $0.date, milliliters: $0.milliliters)
        }
        file.muscleProgress = try context.fetch(FetchDescriptor<MuscleProgress>()).map {
            BackupFile.MuscleProgressItem(
                muscle: $0.muscleRaw, cumulativeSets: $0.cumulativeSets,
                cumulativeVolume: $0.cumulativeVolume, unlockedAt: $0.unlockedAt
            )
        }
        file.xpEvents = try context.fetch(FetchDescriptor<XPEvent>(sortBy: [SortDescriptor(\.date)])).map {
            BackupFile.XP(date: $0.date, source: $0.sourceRaw, points: $0.points)
        }
        file.seenBadges = BadgeSeenStore.seen(defaults).sorted()
        return file
    }

    /// Ersetzt alle Nutzerdaten durch die Sicherung. Die mitgelieferte Übungs- und Lebensmittelbibliothek bleibt.
    @MainActor
    static func restore(_ file: BackupFile, into context: ModelContext, defaults: UserDefaults = .standard) throws {
        // 1. Vorhandene Nutzerdaten entfernen (Sätze/Tage hängen per Cascade dran).
        for session in try context.fetch(FetchDescriptor<WorkoutSession>()) { context.delete(session) }
        for plan in try context.fetch(FetchDescriptor<WorkoutPlan>()) { context.delete(plan) }
        for meal in try context.fetch(FetchDescriptor<MealEntry>()) { context.delete(meal) }
        for template in try context.fetch(FetchDescriptor<MealTemplate>()) { context.delete(template) }
        for water in try context.fetch(FetchDescriptor<WaterEntry>()) { context.delete(water) }
        for measurement in try context.fetch(FetchDescriptor<BodyMeasurement>()) { context.delete(measurement) }
        for day in try context.fetch(FetchDescriptor<HealthDay>()) { context.delete(day) }
        for progress in try context.fetch(FetchDescriptor<MuscleProgress>()) { context.delete(progress) }
        for event in try context.fetch(FetchDescriptor<XPEvent>()) { context.delete(event) }
        for profile in try context.fetch(FetchDescriptor<UserProfile>()) { context.delete(profile) }
        for food in try context.fetch(FetchDescriptor<FoodItem>()) {
            if food.isCustom {
                context.delete(food)
            } else {
                // Mitgelieferte Lebensmittel bleiben, aber ohne Favorit/Verlauf – kommt aus der Sicherung.
                food.isFavorite = false
                food.lastUsed = nil
                food.drinkModeRaw = ""
            }
        }
        for exercise in try context.fetch(FetchDescriptor<Exercise>()) where exercise.isCustom { context.delete(exercise) }
        try context.save()

        // 2. Bibliothek sicherstellen und Übungen nach Schlüssel finden.
        _ = ExerciseLibrary.seed(context)
        FoodCatalog.seedIfNeeded(context)
        var exercises: [String: Exercise] = [:]
        for exercise in try context.fetch(FetchDescriptor<Exercise>()) {
            exercise.userNote = ""
            exercises[exercise.key] = exercise
        }
        for item in file.exercises where exercises[item.key] == nil {
            let exercise = Exercise(
                key: item.key,
                name: item.name,
                equipment: Equipment(rawValue: item.equipment) ?? .other,
                isCompound: item.isCompound,
                instructions: item.instructions,
                isCustom: true
            )
            exercise.isTimed = item.isTimed
            context.insert(exercise)
            exercise.muscles = item.muscles.compactMap { ref in
                guard let muscle = Muscle(rawValue: ref.muscle) else { return nil }
                return ExerciseMuscle(muscle: muscle, role: MuscleRole(rawValue: ref.role) ?? .primary)
            }
            exercises[item.key] = exercise
        }
        for (key, note) in file.exerciseNotes ?? [:] {
            exercises[key]?.userNote = note
        }

        // 3. Profil
        let profile = UserProfile()
        if let p = file.profile {
            profile.name = p.name
            profile.birthDate = p.birthDate
            profile.heightCm = p.heightCm
            profile.sexRaw = p.sex
            profile.goalRaw = p.goal
            profile.activityRaw = p.activity
            profile.calorieGoal = p.calorieGoal
            profile.proteinGoal = p.proteinGoal
            profile.carbsGoal = p.carbsGoal
            profile.fatGoal = p.fatGoal
            profile.waterGoalMl = p.waterGoalMl
            profile.weeklyWorkoutGoal = p.weeklyWorkoutGoal
            profile.hasCompletedOnboarding = p.hasCompletedOnboarding
            profile.experienceRaw = p.experience
            profile.trainingSetupRaw = p.trainingSetup
            profile.sessionMinutes = p.sessionMinutes
            profile.trainingWeekdays = p.trainingWeekdays
            profile.createdAt = p.createdAt
        }
        context.insert(profile)

        // 4. Körpermaße
        for item in file.measurements {
            let measurement = BodyMeasurement(date: item.date, weightKg: item.weightKg)
            measurement.bodyFatPercent = item.bodyFatPercent
            measurement.chestCm = item.chestCm
            measurement.armCm = item.armCm
            measurement.waistCm = item.waistCm
            measurement.legCm = item.legCm
            measurement.systolic = item.systolic
            measurement.diastolic = item.diastolic
            measurement.restingHeartRate = item.restingHeartRate
            measurement.sourceRaw = item.source ?? ""
            context.insert(measurement)
        }
        for item in file.healthDays ?? [] {
            let day = HealthDay(day: item.day)
            day.steps = item.steps
            day.activeKcal = item.activeKcal
            day.restingKcal = item.restingKcal
            day.restingHeartRate = item.restingHeartRate
            day.hrv = item.hrv
            day.sleepHours = item.sleepHours
            context.insert(day)
        }

        // 5. Pläne
        for item in file.plans {
            let plan = WorkoutPlan(name: item.name, isActive: item.isActive)
            plan.createdAt = item.createdAt
            context.insert(plan)
            for dayItem in item.days {
                let day = PlanDay(name: dayItem.name, weekdays: dayItem.weekdays, order: dayItem.order)
                context.insert(day)
                day.plan = plan
                for plannedItem in dayItem.exercises {
                    guard let exercise = exercises[plannedItem.exerciseKey] else { continue }
                    let planned = PlannedExercise(
                        exercise: exercise,
                        targetSets: plannedItem.targetSets,
                        repMin: plannedItem.repMin,
                        repMax: plannedItem.repMax,
                        restSeconds: plannedItem.restSeconds,
                        order: plannedItem.order
                    )
                    context.insert(planned)
                    planned.day = day
                }
            }
        }

        // 6. Trainings
        for item in file.sessions {
            let session = WorkoutSession(startDate: item.startDate, planDayName: item.planDayName)
            session.endDate = item.endDate
            session.note = item.note
            session.healthWorkoutID = item.healthWorkoutID
            session.averageHeartRate = item.averageHeartRate
            session.maxHeartRate = item.maxHeartRate
            session.activeCalories = item.activeCalories
            session.isDeload = item.isDeload ?? false
            context.insert(session)
            for setItem in item.sets {
                let set = SetEntry(
                    exercise: setItem.exerciseKey.flatMap { exercises[$0] },
                    setNumber: setItem.setNumber,
                    weightKg: setItem.weightKg,
                    reps: setItem.reps
                )
                set.rpe = setItem.rpe
                set.note = setItem.note
                set.isDone = setItem.isDone
                set.isPersonalRecord = setItem.isPersonalRecord
                set.completedAt = setItem.completedAt
                set.exerciseOrder = setItem.exerciseOrder
                set.targetRepMin = setItem.targetRepMin
                set.targetRepMax = setItem.targetRepMax
                set.restSeconds = setItem.restSeconds
                context.insert(set)
                set.session = session
            }
        }

        // 7. Lebensmittel: mitgelieferte wiederverwenden (nach Name), eigene neu anlegen.
        var catalog: [String: FoodItem] = [:]
        for food in try context.fetch(FetchDescriptor<FoodItem>()) where !food.isCustom {
            catalog[food.name] = food
        }
        var foods: [Int: FoodItem] = [:]
        for item in file.foods {
            let food: FoodItem
            if !item.isCustom, let existing = catalog[item.name] {
                food = existing
            } else {
                food = FoodItem(name: item.name, kcal: item.kcal, protein: item.protein, carbs: item.carbs, fat: item.fat)
                food.brand = item.brand
                food.barcode = item.barcode
                food.isLiquid = item.isLiquid
                food.servingGrams = item.servingGrams
                food.isCustom = true
                context.insert(food)
            }
            food.isFavorite = item.isFavorite
            food.lastUsed = item.lastUsed
            food.drinkModeRaw = item.drinkMode
            food.creatineFlag = item.isCreatine ?? false
            foods[item.id] = food
        }

        // 8. Mahlzeiten, Wasser, Fortschritt
        for item in file.meals {
            guard let food = item.foodID.flatMap({ foods[$0] }) else { continue }
            let meal = MealEntry(date: item.date, mealType: MealType(rawValue: item.mealType) ?? .snack, food: food, grams: item.grams)
            context.insert(meal)
        }
        for item in file.mealTemplates ?? [] {
            let template = MealTemplate(name: item.name, mealType: MealType(rawValue: item.mealType) ?? .snack, createdAt: item.createdAt)
            template.lastUsed = item.lastUsed
            context.insert(template)
            template.items = item.items.enumerated().compactMap { index, food in
                foods[food.foodID].map { MealTemplateItem(food: $0, grams: food.grams, order: index) }
            }
        }
        for item in file.water {
            context.insert(WaterEntry(date: item.date, milliliters: item.milliliters))
        }
        for item in file.muscleProgress {
            guard let muscle = Muscle(rawValue: item.muscle) else { continue }
            let progress = MuscleProgress(muscle: muscle)
            progress.cumulativeSets = item.cumulativeSets
            progress.cumulativeVolume = item.cumulativeVolume
            progress.unlockedAt = item.unlockedAt
            context.insert(progress)
        }
        for item in file.xpEvents {
            let event = XPEvent(date: item.date, source: XPSource(rawValue: item.source) ?? .set, points: item.points)
            context.insert(event)
        }

        try context.save()
        defaults.set(file.seenBadges.sorted().joined(separator: ","), forKey: BadgeSeenStore.key)
    }

    static func fileName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return "GymTracker-Sicherung-\(formatter.string(from: date)).json"
    }
}

// MARK: - Automatische Sicherung

/// Schreibt beim Verlassen der App eine Sicherung nach „Dateien › Auf meinem iPhone › Gym Tracker › Sicherungen“
/// (eine Datei pro Tag, die letzten 14 Tage bleiben). Hilft bei kaputtem Speicher oder fehlgeschlagenem Update.
/// Achtung: Beim Löschen der App verschwinden auch diese Dateien – daher zusätzlich in iCloud Drive exportieren.
enum AutoBackup {
    static let keep = 14
    static let lastKey = "backup.lastAuto"

    static var folder: URL? {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        return documents.appendingPathComponent("Sicherungen", isDirectory: true)
    }

    static var lastDate: Date? {
        let value = UserDefaults.standard.double(forKey: lastKey)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    @MainActor
    static func run(context: ModelContext, now: Date = Date(), fileName: String? = nil) {
        guard !DemoData.isEnabled, let folder else { return }
        do {
            let file = try Backup.make(from: context, now: now)
            // Leeren Speicher nie über eine gute Sicherung schreiben.
            guard !file.isEmpty else { return }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let data = try Backup.encode(file)
            try data.write(to: folder.appendingPathComponent(fileName ?? Backup.fileName(for: now)), options: .atomic)
            UserDefaults.standard.set(now.timeIntervalSince1970, forKey: lastKey)
            prune(folder)
        } catch {
            // Sicherung ist best effort; die App läuft weiter.
        }
    }

    /// Eigener Dateiname für den Stand direkt vor einem Wiederherstellen (wird nicht automatisch gelöscht).
    static func safetyFileName(now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        return "GymTracker-vor-Wiederherstellung-\(formatter.string(from: now)).json"
    }

    /// Ältere Tagesdateien löschen, nur die neuesten `keep` behalten.
    private static func prune(_ folder: URL) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        let backups = files
            .filter { $0.lastPathComponent.hasPrefix("GymTracker-Sicherung-") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for file in backups.dropFirst(keep) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// Neueste automatische Sicherung (für die Wiederherstellung nach einem Speicherfehler).
    static func newest() -> URL? {
        guard let folder else { return nil }
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.lastPathComponent.hasPrefix("GymTracker-Sicherung-") && $0.pathExtension == "json" }
            .max { $0.lastPathComponent < $1.lastPathComponent }
    }
}

// MARK: - Export-Dokument

/// Für `.fileExporter`: speichert die Sicherung z. B. in iCloud Drive.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
