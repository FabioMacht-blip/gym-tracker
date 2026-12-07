import SwiftData
import XCTest
@testable import GymTracker

@MainActor
final class HealthImportTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private let calendar = Calendar.gym
    private lazy var now: Date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 7, minute: 30))!

    override func setUp() {
        super.setUp()
        container = DataStore.makeContainer(inMemory: true)
    }

    override func tearDown() {
        container = nil
        super.tearDown()
    }

    // MARK: Zusammenfassen

    func testAggregateSumsAndAverages() {
        let values = HealthImport.aggregate(HealthPayload(
            steps: [4200, 3100.4],
            activeKcal: [210.2, 95],
            restingHeartRate: [54, 58],
            hrv: [48.6, 61.4],
            sleep: [3 * 3600, 2.5 * 3600, 1.5 * 3600],
            weightKg: [78.44],
            bodyFat: [0.185],
            systolic: [124],
            diastolic: [79]
        ))
        XCTAssertEqual(values.steps, 7300)
        XCTAssertEqual(values.activeKcal, 305)
        XCTAssertEqual(values.restingHeartRate, 56)
        XCTAssertEqual(values.hrv, 55)
        XCTAssertEqual(values.sleepHours, 7)
        XCTAssertEqual(values.weightKg, 78.4)
        XCTAssertEqual(values.bodyFatPercent, 18.5)
        XCTAssertEqual(values.systolic, 124)
        XCTAssertEqual(values.diastolic, 79)
        XCTAssertTrue(values.rejected.isEmpty)
        XCTAssertEqual(values.names.count, 8)
    }

    func testSleepUnitsAreDetected() {
        XCTAssertEqual(HealthImport.sleepHours(27_000), 7.5, "Sekunden")
        XCTAssertEqual(HealthImport.sleepHours(450), 7.5, "Minuten")
        XCTAssertEqual(HealthImport.sleepHours(7.5), 7.5, "Stunden")
        XCTAssertNil(HealthImport.sleepHours(1300), "21 h = doppelt gezählt (Im Bett + Schlafend)")
        XCTAssertNil(HealthImport.sleepHours(0))
    }

    func testImplausibleValuesAreRejected() {
        let values = HealthImport.aggregate(HealthPayload(steps: [500_000], restingHeartRate: [300], sleep: [80_000], systolic: [80], diastolic: [120]))
        XCTAssertNil(values.steps)
        XCTAssertNil(values.restingHeartRate)
        XCTAssertNil(values.sleepHours)
        XCTAssertNil(values.systolic)
        XCTAssertEqual(Set(values.rejected), ["Schritte", "Ruhepuls", "Schlaf", "Blutdruck"])
        XCTAssertTrue(HealthImportResult(values: values, day: now).message.contains("Unplausibel"))
    }

    // MARK: Link

    func testNumberParsing() {
        XCTAssertEqual(HealthImport.number("78,4 kg"), 78.4)
        XCTAssertEqual(HealthImport.number("8.412"), 8412)
        XCTAssertEqual(HealthImport.number("54.0"), 54)
        XCTAssertEqual(HealthImport.number("1.234,5"), 1234.5)
        XCTAssertEqual(HealthImport.number("0.185"), 0.185)
        XCTAssertEqual(HealthImport.number("12.345.678"), 12_345_678)
        XCTAssertNil(HealthImport.number("kg"))
    }

    func testURLPayload() throws {
        let url = try XCTUnwrap(URL(string: "gymtracker://health?schritte=8.412&schlaf=200%0A232&ruhepuls=54&gewicht=78,4&kfa=0.185&sys=124&dia=79&datum=2026-12-01"))
        let payload = try XCTUnwrap(HealthImport.payload(from: url))
        XCTAssertEqual(payload.steps, [8412])
        XCTAssertEqual(payload.sleep, [200, 232])
        XCTAssertEqual(payload.restingHeartRate, [54])
        XCTAssertEqual(payload.weightKg, [78.4])
        XCTAssertEqual(payload.bodyFat, [0.185])
        XCTAssertEqual(payload.date.map { calendar.component(.day, from: $0) }, 1)
        XCTAssertEqual(HealthImport.aggregate(payload).sleepHours, 7.2)
        XCTAssertNil(HealthImport.payload(from: URL(string: "gymtracker://other?x=1")!))
        XCTAssertNil(HealthImport.payload(from: URL(string: "https://health?x=1")!))
    }

    // MARK: Speichern

    func testApplyUpdatesOneDayAndKeepsOtherValues() throws {
        HealthImport.receive(HealthPayload(steps: [1200], sleep: [27_000], hrv: [60]), context: context, now: now)
        let later = now.addingTimeInterval(14 * 3600)
        HealthImport.receive(HealthPayload(steps: [9800], activeKcal: [480]), context: context, now: later)

        let days = try context.fetch(FetchDescriptor<HealthDay>())
        XCTAssertEqual(days.count, 1)
        let day = try XCTUnwrap(days.first)
        XCTAssertEqual(day.day, calendar.startOfDay(for: now))
        XCTAssertEqual(day.steps, 9800, "Abends: Schritte des ganzen Tages")
        XCTAssertEqual(day.sleepHours, 7.5, "Schlaf vom Morgen bleibt")
        XCTAssertEqual(day.hrv, 60)
        XCTAssertEqual(day.activeKcal, 480)
        XCTAssertEqual(day.updatedAt, later)
        XCTAssertEqual(HealthImport.lastImport, later)

        // Anderes Datum → eigener Tag
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
        HealthImport.receive(HealthPayload(date: yesterday, steps: [7000]), context: context, now: now)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<HealthDay>()), 2)
    }

    func testEmptyPayloadSavesNothing() throws {
        let result = HealthImport.receive(HealthPayload(), context: context, now: now)
        XCTAssertTrue(result.message.contains("Keine Werte"))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<HealthDay>()), 0)
    }

    func testWeightBecomesOneHealthMeasurementWithoutDuplicates() throws {
        let own = BodyMeasurement(date: now.addingTimeInterval(-3600), weightKg: 78.4)
        context.insert(own)
        try context.save()

        // Gleicher Wert wie selbst eingetragen → keine zweite Messung.
        HealthImport.receive(HealthPayload(weightKg: [78.42]), context: context, now: now)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<BodyMeasurement>()), 1)

        // Neuer Wert von der Waage → eine Health-Messung, danach wird sie aktualisiert.
        HealthImport.receive(HealthPayload(weightKg: [78.9], bodyFat: [17.2]), context: context, now: now)
        HealthImport.receive(HealthPayload(weightKg: [79.0], systolic: [122], diastolic: [78]), context: context, now: now)
        let all = try context.fetch(FetchDescriptor<BodyMeasurement>())
        XCTAssertEqual(all.count, 2)
        let health = try XCTUnwrap(all.first(where: \.isFromHealth))
        XCTAssertEqual(health.weightKg, 79.0)
        XCTAssertEqual(health.bodyFatPercent, 17.2)
        XCTAssertEqual(health.systolic, 122)
        XCTAssertEqual(health.diastolic, 78)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<HealthDay>()), 0, "nur Körperwerte → kein Tageseintrag")
    }

    // MARK: Auswertung

    func testSummaryAndCheckRatings() throws {
        var days: [HealthDay] = []
        for offset in 0..<7 {
            let day = HealthDay(day: calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: now))!)
            day.steps = offset == 0 ? 500 : 9000
            day.sleepHours = 5.5
            day.restingHeartRate = 60
            days.append(day)
        }
        let summary = HealthSummary.make(days, now: now)
        XCTAssertEqual(summary.stepsAverage, 9000, "heute zählt bei Schritten nicht mit")
        XCTAssertEqual(summary.sleepAverage, 5.5)
        XCTAssertEqual(summary.daysWithData, 7)
        XCTAssertEqual(summary.latest?.day, calendar.startOfDay(for: now))

        let input = HealthCheckInput.make(profile: nil, measurements: [], meals: [], water: [], sessions: [],
                                          healthDays: days, now: now)
        XCTAssertEqual(input.restingHeartRate, 60)
        let report = HealthCheck.evaluate(input)
        XCTAssertEqual(report.ratings.first { $0.id == "sleep" }?.status, .attention)
        XCTAssertEqual(report.ratings.first { $0.id == "steps" }?.status, .good)
        XCTAssertFalse(report.missing.contains("Ruhepuls"))
        XCTAssertFalse(report.missing.contains { $0.contains("Apple Health") })

        let without = HealthCheck.evaluate(HealthCheckInput.make(profile: nil, measurements: [], meals: [], water: [], sessions: [], now: now))
        XCTAssertTrue(without.missing.contains { $0.contains("Apple Health") })
    }

    func testBackupKeepsHealthDays() throws {
        HealthImport.receive(HealthPayload(steps: [8000], sleep: [7.25], weightKg: [80]), context: context, now: now)
        let file = try Backup.make(from: context)
        XCTAssertEqual(file.healthDays?.first?.steps, 8000)
        XCTAssertEqual(file.measurements.first?.source, "health")

        let fresh = DataStore.makeContainer(inMemory: true)
        try Backup.restore(file, into: fresh.mainContext)
        let restored = try fresh.mainContext.fetch(FetchDescriptor<HealthDay>())
        XCTAssertEqual(restored.first?.sleepHours, 7.25)
        XCTAssertEqual(try fresh.mainContext.fetch(FetchDescriptor<BodyMeasurement>()).first?.isFromHealth, true)
    }
}
