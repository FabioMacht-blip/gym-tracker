import SwiftData
import XCTest
@testable import GymTracker

final class PlanScheduleTests: XCTestCase {
    private typealias Day = PlanSchedule.DayInfo

    func testFixedWeekdayWins() {
        let days = [Day(name: "Oberkörper", weekdays: [1, 4]), Day(name: "Unterkörper", weekdays: [2, 5])]
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 4, recentSessionNames: []), .scheduled(0))
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 5, recentSessionNames: []), .scheduled(1))
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 3, recentSessionNames: []), .rest)
    }

    func testFlexibleDaysRotateAfterLastSession() {
        let days = [Day(name: "Push", weekdays: []), Day(name: "Pull", weekdays: []), Day(name: "Beine", weekdays: [])]
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 3, recentSessionNames: []), .next(0))
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 3, recentSessionNames: ["Push"]), .next(1))
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 3, recentSessionNames: ["Pull", "Push"]), .next(2))
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 3, recentSessionNames: ["Beine"]), .next(0), "nach dem letzten wieder von vorn")
    }

    func testOtherSessionsAreSkippedForRotation() {
        let days = [Day(name: "Push", weekdays: []), Day(name: "Pull", weekdays: [])]
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 1, recentSessionNames: ["Freies Training", "Push"]), .next(1))
    }

    func testTodaysFlexibleDayStaysAfterTraining() {
        let days = [Day(name: "Push", weekdays: []), Day(name: "Pull", weekdays: [])]
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 1, recentSessionNames: ["Push"], trainedTodayName: "Push"), .next(0))
    }

    func testMixedPlanUsesFlexibleDaysOnFreeWeekdays() {
        let days = [Day(name: "Montag", weekdays: [1]), Day(name: "Extra", weekdays: [])]
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 1, recentSessionNames: []), .scheduled(0))
        XCTAssertEqual(PlanSchedule.pick(days: days, weekday: 6, recentSessionNames: []), .next(1))
    }
}

@MainActor
final class PlanLibraryTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() {
        super.setUp()
        container = DataStore.makeContainer(inMemory: true)
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    private func exercise(_ key: String) -> Exercise {
        ExerciseLibrary.seed(context)[key]!
    }

    func testCreateActivatesAndKeepsOldPlans() {
        let first = PlanLibrary.createPlan(named: "Erster", in: context)
        XCTAssertTrue(first.isActive)
        let second = PlanLibrary.createPlan(named: "  Push Pull Beine ", in: context)
        XCTAssertTrue(second.isActive)
        XCTAssertFalse(first.isActive)
        XCTAssertEqual(second.name, "Push Pull Beine")
        XCTAssertEqual(second.sortedDays.map(\.name), ["Training A"])
        XCTAssertTrue(second.sortedDays[0].weekdays.isEmpty, "neue Tage sind flexibel")
        XCTAssertEqual(PlanLibrary.allPlans(context).count, 2)

        PlanLibrary.activate(first, in: context)
        XCTAssertTrue(first.isActive)
        XCTAssertFalse(second.isActive)
    }

    func testAddAndDeleteDays() {
        let plan = PlanLibrary.createPlan(named: "Plan", in: context)
        PlanLibrary.addDay(to: plan, in: context)
        PlanLibrary.addDay(to: plan, in: context)
        XCTAssertEqual(plan.sortedDays.map(\.name), ["Training A", "Training B", "Training C"])
        PlanLibrary.deleteDay(plan.sortedDays[1], from: plan, in: context)
        XCTAssertEqual(plan.sortedDays.map(\.name), ["Training A", "Training C"])
        XCTAssertEqual(plan.sortedDays.map(\.order), [0, 1])
        PlanLibrary.addDay(to: plan, in: context)
        XCTAssertEqual(Set(plan.sortedDays.map(\.name)).count, 3, "keine doppelten Namen")
    }

    func testDuplicateCopiesExercises() {
        let plan = PlanLibrary.createPlan(named: "Original", in: context)
        let day = plan.sortedDays[0]
        day.exercises = [PlannedExercise(exercise: exercise("bench_press"), targetSets: 4, repMin: 6, repMax: 8, restSeconds: 150, order: 0)]
        let copy = PlanLibrary.duplicate(plan, in: context)
        XCTAssertEqual(copy.name, "Original (Kopie)")
        XCTAssertFalse(copy.isActive)
        XCTAssertEqual(copy.sortedDays.first?.sortedExercises.first?.exercise?.key, "bench_press")
        XCTAssertEqual(copy.sortedDays.first?.sortedExercises.first?.targetSets, 4)
        // Änderungen an der Kopie lassen das Original in Ruhe.
        copy.sortedDays[0].sortedExercises[0].targetSets = 2
        XCTAssertEqual(day.sortedExercises[0].targetSets, 4)
    }

    func testDeletingActivePlanActivatesAnother() {
        let old = PlanLibrary.createPlan(named: "Alt", in: context)
        let current = PlanLibrary.createPlan(named: "Neu", in: context)
        PlanLibrary.delete(current, in: context)
        XCTAssertEqual(PlanLibrary.allPlans(context).count, 1)
        XCTAssertTrue(old.isActive)
    }

    func testSaveSessionAsPlan() {
        let session = WorkoutSession(startDate: Date(), planDayName: "Freies Training")
        context.insert(session)
        var sets: [SetEntry] = []
        for (order, key) in ["bench_press", "lat_pulldown"].enumerated() {
            for number in 1...3 {
                let set = SetEntry(exercise: exercise(key), setNumber: number, weightKg: 60, reps: 10 - number)
                set.isDone = true
                set.exerciseOrder = order
                set.targetRepMin = 6
                set.targetRepMax = 10
                set.restSeconds = 120
                sets.append(set)
            }
        }
        let skipped = SetEntry(exercise: exercise("plank"), setNumber: 1, weightKg: 0, reps: 30)
        skipped.exerciseOrder = 2
        sets.append(skipped) // nicht erledigt → nicht im Plan
        session.sets = sets

        let plan = PlanLibrary.savePlan(from: session, name: "Mein Oberkörper", in: context)
        XCTAssertEqual(plan?.name, "Mein Oberkörper")
        XCTAssertFalse(plan?.isActive ?? true)
        let items = plan?.sortedDays.first?.sortedExercises ?? []
        XCTAssertEqual(items.map { $0.exercise?.key }, ["bench_press", "lat_pulldown"])
        XCTAssertEqual(items.map(\.targetSets), [3, 3])
        XCTAssertEqual(items.first?.repMin, 6)
        XCTAssertEqual(items.first?.repMax, 10)
        XCTAssertTrue(plan?.sortedDays.first?.weekdays.isEmpty ?? false)
    }

    func testFlexiblePlanPickOnRealModels() {
        let plan = PlanLibrary.createPlan(named: "PPL", in: context)
        PlanLibrary.addDay(to: plan, in: context)
        let now = Date()
        let done = WorkoutSession(startDate: now.addingTimeInterval(-86_400 * 2), planDayName: "Training A")
        done.endDate = done.startDate.addingTimeInterval(3600)
        context.insert(done)
        let pick = PlanSchedule.pick(plan: plan, sessions: [done], now: now)
        XCTAssertEqual(pick?.day.name, "Training B")
        XCTAssertEqual(pick?.isFlexible, true)
    }
}

final class AppExpiryTests: XCTestCase {
    private let calendar = Calendar.gym

    func testReadsExpirationFromProvisionData() {
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>
        <key>AppIDName</key><string>Gym Tracker</string>
        <key>ExpirationDate</key><date>2026-12-15T18:30:00Z</date>
        </dict></plist>
        """
        var data = Data([0x30, 0x82, 0x0F, 0x00, 0x06, 0x09])   // Anfang eines CMS-Containers
        data.append(Data(plist.utf8))
        data.append(Data([0xA0, 0x82, 0x0B, 0x00]))             // Signatur dahinter
        let date = AppExpiry.readExpiration(fromProvision: data)
        XCTAssertEqual(date, ISO8601DateFormatter().date(from: "2026-12-15T18:30:00Z"))
    }

    func testGarbageGivesNil() {
        XCTAssertNil(AppExpiry.readExpiration(fromProvision: Data([1, 2, 3])))
        XCTAssertNil(AppExpiry.readExpiration(fromProvision: Data("<?xml kein plist".utf8)))
    }

    func testUrgency() {
        let now = Date()
        XCTAssertEqual(AppExpiry.urgency(expiry: now.addingTimeInterval(5 * 86_400), now: now), .fine)
        XCTAssertEqual(AppExpiry.urgency(expiry: now.addingTimeInterval(40 * 3600), now: now), .soon)
        XCTAssertEqual(AppExpiry.urgency(expiry: now.addingTimeInterval(10 * 3600), now: now), .urgent)
        XCTAssertEqual(AppExpiry.urgency(expiry: now.addingTimeInterval(-60), now: now), .expired)
    }

    func testReminderDates() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 10))!
        let expiry = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 9, minute: 30))!
        let dates = AppExpiry.reminderDates(expiry: expiry, now: now, calendar: calendar)
        XCTAssertEqual(dates, [
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 18))!,
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 6, minute: 30))!
        ])
        // Kurz vor Ablauf bleibt nur die Erinnerung, die noch in der Zukunft liegt.
        let late = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 5))!
        XCTAssertEqual(AppExpiry.reminderDates(expiry: expiry, now: late, calendar: calendar).count, 1)
    }

    func testRemainingText() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 10))!
        let tomorrow = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 7, minute: 5))!
        let text = AppExpiry.remainingText(expiry: tomorrow, now: now, calendar: calendar)
        XCTAssertTrue(text.hasPrefix("morgen um"), text)
        XCTAssertTrue(text.contains("7:05"), text)
        let later = calendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 7))!
        XCTAssertTrue(AppExpiry.remainingText(expiry: later, now: now, calendar: calendar).hasPrefix("in 3 Tagen"))
    }
}
