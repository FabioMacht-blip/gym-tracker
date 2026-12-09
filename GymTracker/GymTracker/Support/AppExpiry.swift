import Foundation
import UserNotifications

/// Ablaufdatum der App-Signatur. Mit kostenloser Apple-ID (Sideloadly) läuft die App nach 7 Tagen ab und startet
/// dann nicht mehr, bis sie neu installiert wird. Das Datum steht im Bereitstellungsprofil `embedded.mobileprovision`,
/// das beim Signieren in die App gelegt wird (CMS-Container mit einer XML-Plist darin).
enum AppExpiry {
    private static let notificationIDs = ["app-expiry-day-before", "app-expiry-soon"]

    /// Ablaufdatum der installierten App (nil im Simulator oder ohne Profil).
    static var expirationDate: Date? {
        if DemoData.isEnabled {
            // Screenshot `ablauf`: App läuft morgen früh ab.
            guard UserDefaults.standard.string(forKey: "initialTab") == "ablauf" else { return nil }
            return AppClock.now.addingTimeInterval(20 * 3600)
        }
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        return readExpiration(fromProvision: data)
    }

    /// Liest `ExpirationDate` aus den Rohdaten eines Bereitstellungsprofils.
    static func readExpiration(fromProvision data: Data) -> Date? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex) else { return nil }
        let xml = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(from: xml, format: nil) as? [String: Any] else { return nil }
        return plist["ExpirationDate"] as? Date
    }

    enum Urgency: Equatable {
        /// Mehr als 2 Tage – nichts anzeigen.
        case fine
        /// Höchstens 2 Tage – Hinweis auf „Heute“.
        case soon
        /// Höchstens 1 Tag – deutlicher Hinweis.
        case urgent
        case expired
    }

    static func urgency(expiry: Date, now: Date) -> Urgency {
        let left = expiry.timeIntervalSince(now)
        if left <= 0 { return .expired }
        if left <= 24 * 3600 { return .urgent }
        if left <= 48 * 3600 { return .soon }
        return .fine
    }

    /// „in 3 Tagen“, „morgen um 07:12“, „heute um 18:40“.
    static func remainingText(expiry: Date, now: Date, calendar: Calendar = .gym) -> String {
        let time = expiry.formatted(.dateTime.hour().minute().locale(Fmt.locale))
        if calendar.isDate(expiry, inSameDayAs: now) { return "heute um \(time)" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(expiry, inSameDayAs: tomorrow) {
            return "morgen um \(time)"
        }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: expiry)).day ?? 0
        return "in \(days) Tagen (\(Fmt.weekdayDayMonth(expiry)))"
    }

    /// Erinnerungen: am Vortag um 18 Uhr und 3 Stunden vorher (nur Zeitpunkte in der Zukunft).
    static func reminderDates(expiry: Date, now: Date, calendar: Calendar = .gym) -> [Date] {
        var dates: [Date] = []
        if let dayBefore = calendar.date(byAdding: .day, value: -1, to: expiry),
           let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: dayBefore) {
            dates.append(evening)
        }
        dates.append(expiry.addingTimeInterval(-3 * 3600))
        return dates.filter { $0 > now && $0 < expiry }.sorted()
    }

    /// Plant die Erinnerungen neu (beim Öffnen der App). Nach einer Neuinstallation gilt das neue Datum.
    static func scheduleReminders(now: Date = Date()) {
        guard !DemoData.isEnabled, let expiry = expirationDate else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: notificationIDs)
        let dates = reminderDates(expiry: expiry, now: now)
        let time = expiry.formatted(.dateTime.weekday(.wide).hour().minute().locale(Fmt.locale))
        for (index, date) in dates.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = index == dates.count - 1 && dates.count > 1 ? "Gym Tracker läuft bald ab" : "Gym Tracker neu installieren"
            content.body = "Die App läuft \(time) ab. Installier sie mit Sideloadly neu (über die bestehende App) – deine Daten bleiben erhalten."
            content.sound = .default
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let id = notificationIDs[min(index, notificationIDs.count - 1)]
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
