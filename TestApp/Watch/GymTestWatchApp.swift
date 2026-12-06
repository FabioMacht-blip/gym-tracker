import SwiftUI

@main
struct GymTestWatchApp: App {
    @State private var workout = WorkoutManager()

    var body: some Scene {
        WindowGroup {
            WatchView()
                .environment(workout)
                .tint(Color(red: 0.24, green: 1.0, blue: 0.56))
        }
    }
}
