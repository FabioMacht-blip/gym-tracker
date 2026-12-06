import Foundation
import HealthKit
import Observation

/// Liest testweise Daten aus Apple Health, um zu prüfen, ob der HealthKit-Zugriff
/// mit der kostenlosen Apple-ID funktioniert.
@MainActor
@Observable
final class HealthManager {
    private let store = HKHealthStore()

    var status = "Noch nicht angefragt"
    var errorText: String?
    var steps: Double?
    var activeEnergy: Double?
    var latestHeartRate: Double?
    var heartRateDate: Date?
    var restingHeartRate: Double?
    var workouts: [HKWorkout] = []
    var lastRefresh: Date?

    private let bpm = HKUnit.count().unitDivided(by: .minute())

    private var readTypes: Set<HKObjectType> {
        [
            HKQuantityType(.heartRate),
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.stepCount),
            HKQuantityType(.activeEnergyBurned),
            HKObjectType.workoutType()
        ]
    }

    private var shareTypes: Set<HKSampleType> {
        [
            HKObjectType.workoutType(),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.heartRate)
        ]
    }

    func requestAccess() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            status = "Apple Health ist auf diesem Gerät nicht verfügbar"
            return
        }
        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            status = "Freigabe-Dialog erfolgreich ✅"
            errorText = nil
            await refresh()
        } catch {
            status = "Fehler bei der Freigabe ❌"
            errorText = error.localizedDescription
        }
    }

    func refresh() async {
        let startOfDay = Calendar.current.startOfDay(for: .now)
        let today = HKQuery.predicateForSamples(withStart: startOfDay, end: .now)

        steps = try? await sum(.stepCount, predicate: today, unit: .count())
        activeEnergy = try? await sum(.activeEnergyBurned, predicate: today, unit: .kilocalorie())

        if let sample = try? await latest(.heartRate) {
            latestHeartRate = sample.quantity.doubleValue(for: bpm)
            heartRateDate = sample.endDate
        }
        if let sample = try? await latest(.restingHeartRate) {
            restingHeartRate = sample.quantity.doubleValue(for: bpm)
        }

        let workoutQuery = HKSampleQueryDescriptor(
            predicates: [.workout()],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 5
        )
        workouts = (try? await workoutQuery.result(for: store)) ?? []
        lastRefresh = .now
    }

    private func sum(_ id: HKQuantityTypeIdentifier, predicate: NSPredicate, unit: HKUnit) async throws -> Double? {
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: predicate),
            options: .cumulativeSum
        )
        return try await descriptor.result(for: store)?.sumQuantity()?.doubleValue(for: unit)
    }

    private func latest(_ id: HKQuantityTypeIdentifier) async throws -> HKQuantitySample? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        return try await descriptor.result(for: store).first
    }
}
