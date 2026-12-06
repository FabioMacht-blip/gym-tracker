import Foundation
import SwiftData

@Model
final class UserProfile {
    var name: String = ""
    var birthDate: Date?
    var heightCm: Double?
    var sexRaw: String = Sex.unspecified.rawValue
    var goalRaw: String = FitnessGoal.muscleGain.rawValue
    var activityRaw: String = ActivityLevel.moderate.rawValue
    var calorieGoal: Int = 2600
    var proteinGoal: Int = 150
    var carbsGoal: Int = 300
    var fatGoal: Int = 75
    var waterGoalMl: Int = 3000
    var weeklyWorkoutGoal: Int = 4
    var hasCompletedOnboarding: Bool = false
    var createdAt: Date = Date()

    init() {}

    var sex: Sex {
        get { Sex(rawValue: sexRaw) ?? .unspecified }
        set { sexRaw = newValue.rawValue }
    }

    var goal: FitnessGoal {
        get { FitnessGoal(rawValue: goalRaw) ?? .muscleGain }
        set { goalRaw = newValue.rawValue }
    }

    var activity: ActivityLevel {
        get { ActivityLevel(rawValue: activityRaw) ?? .moderate }
        set { activityRaw = newValue.rawValue }
    }
}

@Model
final class BodyMeasurement {
    var date: Date = Date()
    var weightKg: Double?
    var bodyFatPercent: Double?
    var chestCm: Double?
    var armCm: Double?
    var waistCm: Double?
    var legCm: Double?

    init(date: Date = .now, weightKg: Double? = nil) {
        self.date = date
        self.weightKg = weightKg
    }
}

@Model
final class ProgressPhoto {
    var date: Date = Date()
    /// Dateiname im Dokumente-Ordner der App. Fotos bleiben lokal auf dem Gerät.
    var fileName: String = ""
    var poseRaw: String = PhotoPose.front.rawValue

    init(date: Date = .now, fileName: String, pose: PhotoPose) {
        self.date = date
        self.fileName = fileName
        self.poseRaw = pose.rawValue
    }

    var pose: PhotoPose { PhotoPose(rawValue: poseRaw) ?? .front }
}
