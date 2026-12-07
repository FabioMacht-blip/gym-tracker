import SwiftData
import SwiftUI

struct ProfileView: View {
    @Query private var profiles: [UserProfile]
    @AppStorage("appearance") private var appearance: String = AppearanceSetting.dark.rawValue
    @Query private var sessions: [WorkoutSession]
    @AppStorage(Reminders.Key.training) private var trainingReminder = false
    @AppStorage(Reminders.Key.trainingHour) private var reminderHour = 17
    @AppStorage(Reminders.Key.trainingMinute) private var reminderMinute = 30
    @AppStorage(Reminders.Key.streak) private var streakReminder = true
    @AppStorage(Reminders.Key.recap) private var recapReminder = true

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.gym.date(bySettingHour: reminderHour, minute: reminderMinute, second: 0, of: AppClock.now) ?? AppClock.now
        } set: { date in
            reminderHour = Calendar.gym.component(.hour, from: date)
            reminderMinute = Calendar.gym.component(.minute, from: date)
            reschedule()
        }
    }

    private func reschedule() {
        let records = sessions.filter { $0.endDate != nil }.map { WorkoutRecord($0) }
        let profile = profiles.first
        let input = MotivationInput(now: AppClock.now, records: records, weeklyGoal: profile?.weeklyWorkoutGoal ?? 4)
        Reminders.reschedule(trainingWeekdays: profile?.trainingWeekdays ?? [], streak: StreakEngine.status(input), now: AppClock.now)
    }

    private func toggled(_ isOn: Bool) {
        guard isOn else { reschedule(); return }
        Task {
            _ = await Reminders.requestPermission()
            reschedule()
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let profile = profiles.first {
                    ProfileForm(profile: profile)
                }

                Section {
                    Toggle("Trainingstage", isOn: $trainingReminder)
                        .onChange(of: trainingReminder) { _, isOn in toggled(isOn) }
                        .listRowBackground(Theme.card)
                    if trainingReminder {
                        DatePicker("Uhrzeit", selection: reminderTime, displayedComponents: .hourAndMinute)
                            .listRowBackground(Theme.card)
                    }
                    Toggle("Serie in Gefahr (Samstag)", isOn: $streakReminder)
                        .onChange(of: streakReminder) { _, isOn in toggled(isOn) }
                        .listRowBackground(Theme.card)
                    Toggle("Monatsrückblick", isOn: $recapReminder)
                        .onChange(of: recapReminder) { _, isOn in toggled(isOn) }
                        .listRowBackground(Theme.card)
                } header: {
                    Text("Erinnerungen")
                } footer: {
                    Text("Nur lokal auf deinem iPhone – an deinen Trainingstagen aus dem Plan.")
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

                Section("Quellen") {
                    Text(AnatomyCredits.full)
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .listRowBackground(Theme.card)
                    Text("Lebensmitteldaten beim Scannen: Open Food Facts (ODbL).")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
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
    @Query(sort: \BodyMeasurement.date, order: .reverse) private var measurements: [BodyMeasurement]
    @State private var appliedMessage = false

    private var latestWeight: Double? { measurements.first(where: { $0.weightKg != nil })?.weightKg }
    private var suggestion: NutritionGoals? { profile.suggestedGoals(weightKg: latestWeight, now: AppClock.now) }

    private var birthDate: Binding<Date> {
        Binding(
            get: { profile.birthDate ?? Calendar.gym.date(byAdding: .year, value: -25, to: AppClock.now) ?? AppClock.now },
            set: { profile.birthDate = $0 }
        )
    }

    private var height: Binding<Double> {
        Binding(get: { profile.heightCm ?? 175 }, set: { profile.heightCm = $0 })
    }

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

        Section {
            DatePicker("Geburtsdatum", selection: birthDate, in: ...AppClock.now, displayedComponents: [.date])
                .environment(\.locale, Fmt.locale)
            Stepper("Größe: \(Fmt.number(profile.heightCm ?? 175)) cm", value: height, in: 120...230, step: 1)
            Picker("Geschlecht", selection: Binding(get: { profile.sex }, set: { profile.sex = $0 })) {
                ForEach(Sex.allCases) { sex in
                    Text(sex.title).tag(sex)
                }
            }
            Picker("Alltag", selection: Binding(get: { profile.activity }, set: { profile.activity = $0 })) {
                ForEach(ActivityLevel.allCases) { level in
                    Text(level.title).tag(level)
                }
            }
            NavigationLink {
                BodyDataView()
            } label: {
                LabeledContent("Gewicht & Maße", value: latestWeight.map { "\(Fmt.weight($0)) kg" } ?? "eintragen")
            }
        } header: {
            Text("Körper")
        } footer: {
            Text("„Alltag“ ohne Training: Bürojob = kaum aktiv, viel auf den Beinen = sehr aktiv.")
        }
        .listRowBackground(Theme.card)

        Section {
            if let suggestion {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text("Vorschlag: \(suggestion.calories) kcal · \(suggestion.protein) g Protein · \(suggestion.carbs) g KH · \(suggestion.fat) g Fett · \(Fmt.liters(fromMilliliters: suggestion.waterMl)) l Wasser")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                    Button {
                        withAnimation(.snappy) {
                            profile.apply(suggestion)
                            appliedMessage = true
                        }
                        Haptics.success()
                    } label: {
                        Label(appliedMessage ? "Übernommen" : "Vorschlag übernehmen",
                              systemImage: appliedMessage ? "checkmark.circle.fill" : "wand.and.stars")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }
                .padding(.vertical, Spacing.xs)
            } else {
                Text("Trag Geburtsdatum, Größe und Gewicht ein – dann berechnet die App deine Ziele.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            Stepper("Kalorien: \(profile.calorieGoal) kcal", value: $profile.calorieGoal, in: 1200...5000, step: 50)
            Stepper("Protein: \(profile.proteinGoal) g", value: $profile.proteinGoal, in: 40...300, step: 5)
            Stepper("Kohlenhydrate: \(profile.carbsGoal) g", value: $profile.carbsGoal, in: 50...700, step: 10)
            Stepper("Fett: \(profile.fatGoal) g", value: $profile.fatGoal, in: 20...200, step: 5)
            Stepper("Wasser: \(Fmt.liters(fromMilliliters: profile.waterGoalMl)) l", value: $profile.waterGoalMl, in: 1000...6000, step: 250)
        } header: {
            Text("Tagesziele")
        } footer: {
            Text("Berechnet nach Mifflin-St Jeor mit deinem Alltag und Ziel. Du kannst jeden Wert anpassen.")
        }
        .listRowBackground(Theme.card)
        .onChange(of: suggestion) { _, _ in appliedMessage = false }
    }
}

#Preview {
    ProfileView()
        .modelContainer(DataStore.preview)
        .preferredColorScheme(.dark)
}
