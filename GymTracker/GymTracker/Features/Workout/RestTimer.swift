import Foundation
import Observation
import UserNotifications

/// Pausentimer. Läuft über ein Enddatum (stimmt auch nach App-Wechsel) und
/// meldet sich per Mitteilung, wenn die App im Hintergrund ist.
@Observable
final class RestTimer {
    private(set) var endDate: Date?
    private(set) var total: TimeInterval = 0
    /// Warum diese Pause (z. B. „Schwere Grundübung …“).
    private(set) var reason = ""
    /// Was danach kommt (z. B. „Bankdrücken · Satz 3 · 80 kg × 8“).
    private(set) var next: String?
    /// Großer türkiser Bildschirm (false = kleine Leiste unten, um z. B. Gewichte zu ändern).
    var isMinimized = false
    private static let notificationID = "rest-timer"

    var isRunning: Bool { endDate != nil }

    func remaining(at date: Date) -> TimeInterval {
        guard let endDate else { return 0 }
        return max(0, endDate.timeIntervalSince(date))
    }

    func progress(at date: Date) -> Double {
        guard total > 0 else { return 0 }
        return 1 - remaining(at: date) / total
    }

    func start(seconds: Int, reason: String = "", next: String? = nil) {
        guard seconds > 0 else { return }
        self.reason = reason
        self.next = next
        isMinimized = false
        total = TimeInterval(seconds)
        endDate = Date().addingTimeInterval(total)
        scheduleNotification()
    }

    func add(_ seconds: TimeInterval) {
        guard let endDate else { return }
        let newEnd = endDate.addingTimeInterval(seconds)
        if newEnd <= Date() {
            stop()
            return
        }
        self.endDate = newEnd
        total = max(total + seconds, 1)
        scheduleNotification()
    }

    func stop() {
        endDate = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
    }

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func scheduleNotification() {
        guard let endDate else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
        let interval = endDate.timeIntervalSinceNow
        guard interval > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Pause vorbei"
        content.body = "Weiter geht's mit dem nächsten Satz."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger))
    }
}
