import Foundation
import SwiftData

@Model
final class Streak {
    var typeRaw: String = StreakType.week.rawValue
    var current: Int = 0
    var best: Int = 0
    var jokersLeft: Int = 1
    var lastUpdated: Date = Date()

    init(type: StreakType) {
        self.typeRaw = type.rawValue
    }

    var type: StreakType { StreakType(rawValue: typeRaw) ?? .week }
}

@Model
final class XPEvent {
    var date: Date = Date()
    var sourceRaw: String = XPSource.set.rawValue
    var points: Int = 0

    init(date: Date = .now, source: XPSource, points: Int) {
        self.date = date
        self.sourceRaw = source.rawValue
        self.points = points
    }
}

@Model
final class Achievement {
    var key: String = ""
    var category: String = ""
    var tierRaw: Int = AchievementTier.none.rawValue
    var progress: Double = 0
    var achievedAt: Date?

    init(key: String, category: String) {
        self.key = key
        self.category = category
    }

    var tier: AchievementTier { AchievementTier(rawValue: tierRaw) ?? .none }
}

@Model
final class WeeklyRecap {
    var weekStart: Date = Date()
    /// Berechnete Kennzahlen als JSON (flexibel erweiterbar).
    var metrics: Data?
    var seen: Bool = false

    init(weekStart: Date) {
        self.weekStart = weekStart
    }
}
