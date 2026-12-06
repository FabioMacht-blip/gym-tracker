import Foundation

/// Grobe Muskelgruppen für Auswahl ("Fokus") und Filter.
enum MuscleGroup: String, CaseIterable, Identifiable {
    case chest, back, shoulders, arms, core, legs, glutes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chest: "Brust"
        case .back: "Rücken"
        case .shoulders: "Schultern"
        case .arms: "Arme"
        case .core: "Bauch"
        case .legs: "Beine"
        case .glutes: "Gesäß"
        }
    }

    var muscles: [Muscle] {
        switch self {
        case .chest: [.chest]
        case .back: [.lats, .traps, .lowerBack]
        case .shoulders: [.frontDelts, .sideDelts, .rearDelts]
        case .arms: [.biceps, .triceps, .forearms]
        case .core: [.abs, .obliques]
        case .legs: [.quads, .hamstrings, .adductors, .calves]
        case .glutes: [.glutes]
        }
    }

    /// Seite, auf der die Gruppe am besten zu sehen ist.
    var displaySide: BodySide {
        switch self {
        case .back, .glutes: .back
        default: .front
        }
    }
}
