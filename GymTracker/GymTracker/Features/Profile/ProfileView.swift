import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ProfileView: View {
    @Query private var profiles: [UserProfile]
    @AppStorage("appearance") private var appearance: String = AppearanceSetting.dark.rawValue
    @Query private var sessions: [WorkoutSession]
    @AppStorage(Reminders.Key.training) private var trainingReminder = false
    @AppStorage(Reminders.Key.trainingHour) private var reminderHour = 17
    @AppStorage(Reminders.Key.trainingMinute) private var reminderMinute = 30
    @AppStorage(Reminders.Key.streak) private var streakReminder = true
    @AppStorage(Reminders.Key.recap) private var recapReminder = true
    @AppStorage(RestAdvisor.baseKey) private var restBase = RestAdvisor.standard
    @AppStorage(RestAdvisor.autoKey) private var restAuto = true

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
                Section {
                    if let expiry = AppExpiry.expirationDate {
                        LabeledContent {
                            Text(expiry.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute().locale(Fmt.locale)))
                        } label: {
                            Label("App gültig bis", systemImage: "clock.arrow.2.circlepath")
                        }
                    }
                    NavigationLink {
                        HealthCheckView()
                    } label: {
                        Label("Dein Gesundheits-Check", systemImage: "heart.text.square.fill")
                    }
                    NavigationLink {
                        HealthDataView()
                    } label: {
                        Label("Apple Health verbinden", systemImage: "heart.circle.fill")
                    }
                    NavigationLink {
                        ActivityHistoryView()
                    } label: {
                        Label("Verlauf (30 Tage) & zurücksetzen", systemImage: "clock.arrow.circlepath")
                    }
                }
                .listRowBackground(Theme.card)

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

                Section {
                    Stepper("Standard-Pause: \(RestAdvisor.format(restBase)) min", value: $restBase, in: 60...240, step: 15)
                    Toggle("An die Übung anpassen", isOn: $restAuto)
                } header: {
                    Text("Pause zwischen Sätzen")
                } footer: {
                    Text(restAuto
                         ? "Grundübungen \(RestAdvisor.format(restBase)), schwere Grundübungen (bis 6 Wdh.) \(RestAdvisor.format(RestAdvisor.clamp(restBase + 60))), Isolationsübungen \(RestAdvisor.format(RestAdvisor.clamp(restBase - 30))). Nach jedem Satz wird der Bildschirm türkis."
                         : "Jede Übung nutzt die Pause aus deinem Plan (Plan-Editor). Nach jedem Satz wird der Bildschirm türkis.")
                }
                .listRowBackground(Theme.card)

                BackupSection()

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

/// Datensicherung: Export nach iCloud Drive/Dateien, Wiederherstellen, Stand der automatischen Sicherung.
private struct BackupSection: View {
    @Environment(\.modelContext) private var context
    @State private var exportDocument: BackupDocument?
    @State private var showsExporter = false
    @State private var showsImporter = false
    @State private var pendingRestore: BackupFile?
    @State private var message: String?
    @State private var lastAuto = AutoBackup.lastDate

    var body: some View {
        Section {
            Button {
                export()
            } label: {
                Label("Sicherung exportieren", systemImage: "square.and.arrow.up")
            }
            .listRowBackground(Theme.card)

            Button {
                showsImporter = true
            } label: {
                Label("Sicherung wiederherstellen", systemImage: "arrow.counterclockwise")
            }
            .listRowBackground(Theme.card)

            LabeledContent("Automatisch gesichert", value: lastAutoText)
                .listRowBackground(Theme.card)
        } header: {
            Text("Datensicherung")
        } footer: {
            Text("Alle Trainings, Mahlzeiten, Wasser und Körpermaße werden auf dem iPhone gespeichert und bleiben beim Neu-Signieren erhalten. Beim Verlassen der App entsteht automatisch eine Tagessicherung (Dateien › Auf meinem iPhone › Gym Tracker › Sicherungen). Wird die App gelöscht, ist auch die weg – exportiere daher ab und zu nach iCloud Drive.")
        }
        .fileExporter(
            isPresented: $showsExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: Backup.fileName(for: AppClock.now)
        ) { result in
            switch result {
            case .success: message = "Sicherung gespeichert."
            case .failure(let error): message = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $showsImporter, allowedContentTypes: [.json]) { result in
            load(result)
        }
        .confirmationDialog(
            "Alle Daten ersetzen?",
            isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }),
            titleVisibility: .visible
        ) {
            Button("Ersetzen", role: .destructive) { restore() }
            Button("Abbrechen", role: .cancel) { pendingRestore = nil }
        } message: {
            if let file = pendingRestore {
                Text("Sicherung vom \(file.createdAt.formatted(.dateTime.day().month().year().locale(Fmt.locale))): \(file.summary). Die aktuellen Daten werden dabei überschrieben.")
            }
        }
        .alert(
            "Datensicherung",
            isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    private var lastAutoText: String {
        guard let lastAuto else { return DemoData.isEnabled ? "im Demo-Modus aus" : "noch nicht" }
        return lastAuto.formatted(.dateTime.day().month().hour().minute().locale(Fmt.locale))
    }

    private func export() {
        do {
            let file = try Backup.make(from: context)
            exportDocument = BackupDocument(data: try Backup.encode(file))
            showsExporter = true
        } catch {
            message = "Export fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    private func load(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            message = error.localizedDescription
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                pendingRestore = try Backup.decode(data)
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func restore() {
        guard let file = pendingRestore else { return }
        pendingRestore = nil
        do {
            // Vorher den aktuellen Stand sichern, falls die falsche Datei gewählt wurde.
            AutoBackup.run(context: context, fileName: AutoBackup.safetyFileName())
            try Backup.restore(file, into: context)
            Haptics.success()
            message = "Wiederhergestellt: \(file.summary)."
        } catch {
            message = "Wiederherstellen fehlgeschlagen: \(error.localizedDescription)"
        }
        lastAuto = AutoBackup.lastDate
    }
}
