import SwiftUI

@main
struct GymTestApp: App {
    @State private var health = HealthManager()
    @State private var connector = PhoneConnector()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(health)
                .environment(connector)
                .preferredColorScheme(.dark)
                .tint(Color(red: 0.24, green: 1.0, blue: 0.56))
        }
    }
}
