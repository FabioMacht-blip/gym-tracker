import SwiftData
import SwiftUI

struct ProfileView: View {
    @Query private var profiles: [UserProfile]
    @AppStorage("appearance") private var appearance: String = AppearanceSetting.dark.rawValue

    var body: some View {
        NavigationStack {
            Form {
                if let profile = profiles.first {
                    ProfileForm(profile: profile)
                }

                Section("Darstellung") {
                    Picker("Modus", selection: $appearance) {
                        ForEach(AppearanceSetting.allCases) { option in
                            Text(option.title).tag(option.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Theme.card)
                }

                Section("Entwicklung") {
                    NavigationLink {
                        ShowcaseView()
                    } label: {
                        Label("Design-Showcase", systemImage: "paintpalette.fill")
                    }
                    .listRowBackground(Theme.card)
                    LabeledContent("Version", value: appVersion)
                        .listRowBackground(Theme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .floatingTabBarInset()
            .navigationTitle("Profil")
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }
}

private struct ProfileForm: View {
    @Bindable var profile: UserProfile

    var body: some View {
        Section("Über dich") {
            TextField("Name", text: $profile.name)
            Picker("Ziel", selection: Binding(get: { profile.goal }, set: { profile.goal = $0 })) {
                ForEach(FitnessGoal.allCases) { goal in
                    Text(goal.title).tag(goal)
                }
            }
            Stepper("Trainings pro Woche: \(profile.weeklyWorkoutGoal)", value: $profile.weeklyWorkoutGoal, in: 1...7)
        }
        .listRowBackground(Theme.card)

        Section("Tagesziele") {
            Stepper("Kalorien: \(profile.calorieGoal) kcal", value: $profile.calorieGoal, in: 1200...5000, step: 50)
            Stepper("Protein: \(profile.proteinGoal) g", value: $profile.proteinGoal, in: 40...300, step: 5)
            Stepper("Kohlenhydrate: \(profile.carbsGoal) g", value: $profile.carbsGoal, in: 50...700, step: 10)
            Stepper("Fett: \(profile.fatGoal) g", value: $profile.fatGoal, in: 20...200, step: 5)
            Stepper("Wasser: \(Fmt.liters(fromMilliliters: profile.waterGoalMl)) l", value: $profile.waterGoalMl, in: 1000...6000, step: 250)
        }
        .listRowBackground(Theme.card)
    }
}

#Preview {
    ProfileView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
