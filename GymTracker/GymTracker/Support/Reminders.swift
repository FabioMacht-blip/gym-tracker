import Foundation
import UserNotifications

/// Lokale Erinnerungen (ohne Server): Trainingstage, Serie in Gefahr, Monatsrückblick.
enum Reminders {
    enum Key {
        static let training = "reminder.training"
        static let trainingHour = "reminder.training.hour"
        static let trainingMinute = "reminder.training.minute"
        static let streak = "reminder.streak"
        static let recap = "reminder.recap"
    }

    private static let trainingPrefix = "training-day-"
    private static let streakID = "streak-at-risk"
    private static let recapID = "month-recap"

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Alle Erinnerungen neu planen – nach jedem Training, beim Öffnen der App und bei Änderungen in den Einstellungen.
    static func reschedule(trainingWeekdays: [Int], streak: StreakStatus, now: Date, calendar: Calendar = .gym,
                           defaults: UserDefaults = .standard) {
        guard !DemoData.isEnabled else { return }
        let center = UNUserNotificationCenter.current()
        let ids = (1...7).map { "\(trainingPrefix)\($0)" } + [streakID, recapID]
        center.removePendingNotificationRequests(withIdentifiers: ids)

        // Trainingstage
        if defaults.bool(forKey: Key.training) {
            let hour = defaults.object(forKey: Key.trainingHour) as? Int ?? 17
            let minute = defaults.object(forKey: Key.trainingMinute) as? Int ?? 30
            for weekday in Set(trainingWeekdays) {
                var components = DateComponents()
                components.weekday = weekday % 7 + 1 // ISO (1 = Mo) → Apple (1 = So)
                components.hour = hour
                components.minute = minute
                let content = UNMutableNotificationContent()
                content.title = "Heute ist Trainingstag 💪"
                content.body = streak.current > 0
                    ? "Halte deine Serie am Laufen – \(streak.current) \(streak.current == 1 ? "Woche" : "Wochen") und es geht weiter."
                    : "Dein Plan wartet. Schon ein kurzes Training zählt."
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                center.add(UNNotificationRequest(identifier: "\(trainingPrefix)\(weekday)", content: content, trigger: trigger))
            }
        }

        // Serie in Gefahr: Samstag 18 Uhr dieser Woche, falls das Wochenziel noch offen ist
        if defaults.object(forKey: Key.streak) as? Bool ?? true, streak.isAtRisk,
           let saturday = calendar.date(byAdding: .day, value: 5, to: calendar.startOfWeek(for: now)),
           let fire = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: saturday), fire > now {
            let content = UNMutableNotificationContent()
            content.title = "Deine Serie ist in Gefahr 🔥"
            content.body = streak.remainingThisWeek == 1
                ? "Noch 1 Training bis Sonntag, dann hält deine \(streak.current)-Wochen-Serie."
                : "Noch \(streak.remainingThisWeek) Trainings bis Sonntag für deine Serie."
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire), repeats: false
            )
            center.add(UNNotificationRequest(identifier: streakID, content: content, trigger: trigger))
        }

        // Monatsrückblick: am 1. des nächsten Monats um 9 Uhr
        if defaults.object(forKey: Key.recap) as? Bool ?? true,
           let month = calendar.dateInterval(of: .month, for: now),
           let fire = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: month.end) {
            let content = UNMutableNotificationContent()
            content.title = "Dein Monatsrückblick ist da ✨"
            content.body = "Sieh dir an, was du im letzten Monat geschafft hast."
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire), repeats: false
            )
            center.add(UNNotificationRequest(identifier: recapID, content: content, trigger: trigger))
        }
    }
}
