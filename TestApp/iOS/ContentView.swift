import HealthKit
import SwiftUI

struct ContentView: View {
    @Environment(HealthManager.self) private var health
    @Environment(PhoneConnector.self) private var connector

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Diese Test-App prüft, ob Apple Health und die Apple Watch mit der kostenlosen Installation funktionieren.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("1 · Apple Health") {
                    Button {
                        Task { await health.requestAccess() }
                    } label: {
                        Label("Health-Zugriff erlauben", systemImage: "heart.text.square")
                    }
                    row("Status", health.status)
                    if let error = health.errorText {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section("2 · Daten von heute") {
                    row("Schritte", format(health.steps, digits: 0))
                    row("Aktive Kalorien", format(health.activeEnergy, digits: 0, suffix: " kcal"))
                    row("Letzter Puls", format(health.latestHeartRate, digits: 0, suffix: " bpm"))
                    if let date = health.heartRateDate {
                        row("Gemessen", date.formatted(date: .abbreviated, time: .shortened))
                    }
                    row("Ruhepuls", format(health.restingHeartRate, digits: 0, suffix: " bpm"))
                }

                Section("3 · Letzte Trainings") {
                    if health.workouts.isEmpty {
                        Text("Keine Trainings gefunden")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(health.workouts, id: \.uuid) { workout in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(workout.endDate.formatted(date: .abbreviated, time: .shortened))
                            Text("\(Int(workout.duration / 60)) min · \(workout.workoutActivityType == .traditionalStrengthTraining ? "Krafttraining" : "Training")")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("4 · Apple Watch") {
                    row("Watch gekoppelt", connector.isPaired ? "Ja ✅" : "Nein")
                    row("Watch-App installiert", connector.isWatchAppInstalled ? "Ja ✅" : "Nein")
                    if let message = connector.lastMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.tint)
                    } else {
                        Text("Starte auf der Watch ein Test-Training und beende es nach 1–2 Minuten. Die Zusammenfassung erscheint dann hier.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if let refresh = health.lastRefresh {
                    Section {
                        Text("Aktualisiert: \(refresh.formatted(date: .omitted, time: .standard))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Gym Test")
            .refreshable { await health.refresh() }
            .toolbar {
                Button {
                    Task { await health.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        LabeledContent(title, value: value)
    }

    private func format(_ value: Double?, digits: Int, suffix: String = "") -> String {
        guard let value else { return "–" }
        return value.formatted(.number.precision(.fractionLength(digits)).locale(Locale(identifier: "de_DE"))) + suffix
    }
}
