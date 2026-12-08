import XCTest
@testable import GymTracker

final class CreatineTests: XCTestCase {
    private let calendar = Calendar.gym
    /// Donnerstag, 10. Dezember 2026, 10 Uhr.
    private lazy var now: Date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 10))!

    private func daysAgo(_ days: Int, hour: Int = 8) -> Date {
        let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now))!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
    }

    func testRecognizesCreatineProducts() {
        XCTAssertTrue(Creatine.looksLikeCreatine("Ultrapure Creatine Monohydrate"))
        XCTAssertTrue(Creatine.looksLikeCreatine("Kreatin Pulver"))
        XCTAssertTrue(Creatine.looksLikeCreatine("Creapure Pulver"))
        XCTAssertFalse(Creatine.looksLikeCreatine("Skyr Natur"))
    }

    func testFoodItemCreatineIsNoDrink() {
        let item = FoodItem(name: "Creatine Monohydrate", kcal: 0, protein: 0, carbs: 0, fat: 0)
        XCTAssertTrue(item.isCreatine)
        XCTAssertFalse(item.canCountAsWater)

        let flagged = FoodItem(name: "Pulver XY", kcal: 0, protein: 0, carbs: 0, fat: 0)
        XCTAssertFalse(flagged.isCreatine)
        flagged.creatineFlag = true
        XCTAssertTrue(flagged.isCreatine)
    }

    func testStreakCountsUpToYesterdayWhileTodayIsOpen() {
        let intakes = (1...5).map { CreatineIntake(date: daysAgo($0), grams: 5) }
        let status = CreatineTracker.status(intakes: intakes, dose: 5, now: now, calendar: calendar)
        XCTAssertEqual(status.streak, 5)
        XCTAssertFalse(status.isDoneToday)
        XCTAssertEqual(status.remaining, 5)
    }

    func testTodayCountsOnceTaken() {
        let intakes = (0...5).map { CreatineIntake(date: daysAgo($0), grams: 5) }
        let status = CreatineTracker.status(intakes: intakes, dose: 5, now: now, calendar: calendar)
        XCTAssertTrue(status.isDoneToday)
        XCTAssertEqual(status.streak, 6)
        XCTAssertEqual(status.progress, 1)
    }

    func testPartialDosesAddUp() {
        var intakes = [CreatineIntake(date: daysAgo(0, hour: 7), grams: 2)]
        var status = CreatineTracker.status(intakes: intakes, dose: 5, now: now, calendar: calendar)
        XCTAssertFalse(status.isDoneToday)
        XCTAssertEqual(status.remaining, 3)
        intakes.append(CreatineIntake(date: daysAgo(0, hour: 9), grams: 2.5))
        status = CreatineTracker.status(intakes: intakes, dose: 5, now: now, calendar: calendar)
        XCTAssertTrue(status.isDoneToday, "4,5 g von 5 g zählen (90 %)")
    }

    func testGapBreaksStreak() {
        let intakes = [1, 2, 4, 5, 6].map { CreatineIntake(date: daysAgo($0), grams: 5) }
        let status = CreatineTracker.status(intakes: intakes, dose: 5, now: now, calendar: calendar)
        XCTAssertEqual(status.streak, 2)
    }

    func testFutureEntriesAreIgnored() {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        let status = CreatineTracker.status(intakes: [CreatineIntake(date: tomorrow, grams: 5)], dose: 5, now: now, calendar: calendar)
        XCTAssertEqual(status.todayGrams, 0)
        XCTAssertNil(status.lastTaken)
    }

    func testWeekStartsMonday() {
        let intakes = [CreatineIntake(date: daysAgo(3), grams: 5), CreatineIntake(date: daysAgo(1), grams: 2)]
        let status = CreatineTracker.status(intakes: intakes, dose: 5, now: now, calendar: calendar)
        XCTAssertEqual(status.week.count, 7)
        XCTAssertEqual(calendar.component(.weekday, from: status.week[0].day), 2, "Montag")
        XCTAssertTrue(status.week[0].isDone)   // Montag = vor 3 Tagen
        XCTAssertFalse(status.week[2].isDone)  // Mittwoch: nur 2 g
        XCTAssertEqual(status.week[2].grams, 2)
    }

    func testDoseDefault() {
        let defaults = UserDefaults(suiteName: "creatine-test")!
        defaults.removePersistentDomain(forName: "creatine-test")
        XCTAssertEqual(Creatine.dose(defaults), 5)
        defaults.set(3.0, forKey: Creatine.doseKey)
        XCTAssertEqual(Creatine.dose(defaults), 3)
    }
}
