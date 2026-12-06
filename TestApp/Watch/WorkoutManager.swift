import Foundation
import HealthKit
import Observation

/// Startet ein Krafttraining auf der Watch (HKWorkoutSession), misst live Puls und Kalorien
/// und speichert das Training am Ende in Apple Health.
@MainActor
@Observable
final class WorkoutManager: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    var heartRate: Double = 0
    var averageHeartRate: Double = 0
    var activeEnergy: Double = 0
    var startDate: Date?
    var isRunning = false
    var status = "Bereit"

    private let bpm = HKUnit.count().unitDivided(by: .minute())

    override init() {
        super.init()
        _ = WatchConnector.shared
    }

    func requestAuthorization() async {
        let share: Set<HKSampleType> = [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate)]
        let read: Set<HKObjectType> = [HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned), HKObjectType.workoutType()]
        do {
            try await store.requestAuthorization(toShare: share, read: read)
            status = "Health freigegeben ✅"
        } catch {
            status = "Health-Fehler: \(error.localizedDescription)"
        }
    }

    func start() async {
        await requestAuthorization()

        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor

        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            session.delegate = self
            builder.delegate = self
            self.session = session
            self.builder = builder

            let start = Date()
            session.startActivity(with: start)
            try await builder.beginCollection(at: start)

            heartRate = 0
            activeEnergy = 0
            startDate = start
            isRunning = true
            status = "Training läuft"
        } catch {
            status = "Start fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    func end() {
        status = "Wird gespeichert …"
        session?.end()
    }

    private func finish(at date: Date) async {
        guard let builder else { return }
        do {
            try await builder.endCollection(at: date)
            let workout = try await builder.finishWorkout()
            let minutes = Int((workout?.duration ?? date.timeIntervalSince(startDate ?? date)) / 60)
            let summary = "Watch-Training gespeichert ✅ \(minutes) min · \(Int(activeEnergy)) kcal · Ø-Puls \(Int(averageHeartRate)) bpm"
            status = summary
            WatchConnector.shared.send(summary: summary)
        } catch {
            status = "Speichern fehlgeschlagen: \(error.localizedDescription)"
        }
        isRunning = false
        session = nil
        self.builder = nil
    }

    // MARK: - HKWorkoutSessionDelegate

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {
        guard toState == .ended else { return }
        Task { @MainActor in await self.finish(at: date) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor in self.status = "Fehler: \(message)" }
    }

    // MARK: - HKLiveWorkoutBuilderDelegate

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let unit = HKUnit.count().unitDivided(by: .minute())
        let heartStats = workoutBuilder.statistics(for: HKQuantityType(.heartRate))
        let current = heartStats?.mostRecentQuantity()?.doubleValue(for: unit)
        let average = heartStats?.averageQuantity()?.doubleValue(for: unit)
        let energy = workoutBuilder.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        Task { @MainActor in
            if let current { self.heartRate = current }
            if let average { self.averageHeartRate = average }
            if let energy { self.activeEnergy = energy }
        }
    }
}
