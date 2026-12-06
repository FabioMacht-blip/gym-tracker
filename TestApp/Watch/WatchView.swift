import SwiftUI

struct WatchView: View {
    @Environment(WorkoutManager.self) private var workout

    var body: some View {
        if workout.isRunning {
            running
        } else {
            idle
        }
    }

    private var idle: some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("Gym Test")
                    .font(.headline)
                Button {
                    Task { await workout.start() }
                } label: {
                    Label("Training starten", systemImage: "figure.strengthtraining.traditional")
                }
                .tint(.green)
                Button("Health erlauben") {
                    Task { await workout.requestAuthorization() }
                }
                Text(workout.status)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var running: some View {
        VStack(spacing: 6) {
            if let start = workout.startDate {
                TimelineView(.periodic(from: start, by: 1)) { context in
                    Text(Duration.seconds(context.date.timeIntervalSince(start)).formatted(.time(pattern: .minuteSecond)))
                        .font(.system(.title3, design: .rounded).monospacedDigit())
                        .foregroundStyle(.yellow)
                }
            }
            HStack {
                Image(systemName: "heart.fill")
                    .foregroundStyle(.red)
                Text(workout.heartRate > 0 ? "\(Int(workout.heartRate))" : "--")
                    .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                Text("bpm")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Text("\(Int(workout.activeEnergy)) kcal")
                .font(.system(.body, design: .rounded).monospacedDigit())
            Button("Beenden", role: .destructive) {
                workout.end()
            }
        }
    }
}
