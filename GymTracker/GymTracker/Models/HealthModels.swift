import Foundation
import SwiftData

/// Tageswerte aus Apple Health, übertragen per Kurzbefehl (seit v1.3). Ein Eintrag pro Tag.
/// Alle Werte optional: Es wird nur gespeichert, was der Kurzbefehl mitschickt.
@Model
final class HealthDay {
    /// Tagesbeginn (`Calendar.gym.startOfDay`).
    var day: Date = Date()
    var steps: Int?
    var activeKcal: Double?
    var restingKcal: Double?
    var restingHeartRate: Double?
    /// Herzfrequenzvariabilität (SDNN) in ms.
    var hrv: Double?
    var sleepHours: Double?
    var updatedAt: Date = Date()

    init(day: Date) {
        self.day = day
    }

    var hasValues: Bool {
        steps != nil || activeKcal != nil || restingKcal != nil || restingHeartRate != nil || hrv != nil || sleepHours != nil
    }
}
