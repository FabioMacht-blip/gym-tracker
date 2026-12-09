import Foundation

// Alle Enums werden in SwiftData als String (rawValue) gespeichert, damit sich
// Daten später leicht migrieren und filtern lassen.

enum Sex: String, CaseIterable, Identifiable, Codable {
    case male, female, unspecified
    var id: String { rawValue }
    var title: String {
        switch self {
        case .male: "Männlich"
        case .female: "Weiblich"
        case .unspecified: "Keine Angabe"
        }
    }
}

enum FitnessGoal: String, CaseIterable, Identifiable, Codable {
    case muscleGain, fatLoss, recomposition
    var id: String { rawValue }
    var title: String {
        switch self {
        case .muscleGain: "Muskelaufbau"
        case .fatLoss: "Fettabbau"
        case .recomposition: "Rekomposition"
        }
    }
    var icon: String {
        switch self {
        case .muscleGain: "dumbbell.fill"
        case .fatLoss: "flame.fill"
        case .recomposition: "arrow.triangle.2.circlepath"
        }
    }
}

enum Experience: String, CaseIterable, Identifiable, Codable {
    case beginner, intermediate, advanced
    var id: String { rawValue }
    var title: String {
        switch self {
        case .beginner: "Anfänger"
        case .intermediate: "Fortgeschritten"
        case .advanced: "Erfahren"
        }
    }
    var subtitle: String {
        switch self {
        case .beginner: "Weniger als 6 Monate regelmäßig trainiert"
        case .intermediate: "6 Monate bis 2 Jahre"
        case .advanced: "Mehr als 2 Jahre, kennt die Übungen gut"
        }
    }
    var icon: String {
        switch self {
        case .beginner: "leaf.fill"
        case .intermediate: "flame.fill"
        case .advanced: "bolt.fill"
        }
    }
}

enum TrainingSetup: String, CaseIterable, Identifiable, Codable {
    case gym, dumbbells, bodyweight
    var id: String { rawValue }
    var title: String {
        switch self {
        case .gym: "Fitnessstudio"
        case .dumbbells: "Zuhause mit Kurzhanteln"
        case .bodyweight: "Nur Körpergewicht"
        }
    }
    var subtitle: String {
        switch self {
        case .gym: "Langhantel, Kurzhanteln, Kabelzug, Maschinen"
        case .dumbbells: "Kurzhanteln, Bank, evtl. Klimmzugstange"
        case .bodyweight: "Ohne Geräte – überall möglich"
        }
    }
    var icon: String {
        switch self {
        case .gym: "dumbbell.fill"
        case .dumbbells: "house.fill"
        case .bodyweight: "figure.core.training"
        }
    }
    /// Bild aus dem Icon-Set (Einrichtung).
    var illustration: Illustration {
        switch self {
        case .gym: .barbell
        case .dumbbells: .dumbbell
        case .bodyweight: .pushUp
        }
    }

    var equipment: Set<Equipment> {
        switch self {
        case .gym: Set(Equipment.allCases)
        case .dumbbells: [.dumbbell, .bodyweight, .band, .kettlebell]
        case .bodyweight: [.bodyweight, .band]
        }
    }
}

enum ActivityLevel: String, CaseIterable, Identifiable, Codable {
    case sedentary, light, moderate, high, veryHigh
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sedentary: "Kaum aktiv"
        case .light: "Leicht aktiv"
        case .moderate: "Mäßig aktiv"
        case .high: "Sehr aktiv"
        case .veryHigh: "Extrem aktiv"
        }
    }
    /// Multiplikator für den Grundumsatz (PAL-Faktor).
    var factor: Double {
        switch self {
        case .sedentary: 1.2
        case .light: 1.375
        case .moderate: 1.55
        case .high: 1.725
        case .veryHigh: 1.9
        }
    }
}

enum MealType: String, CaseIterable, Identifiable, Codable {
    case breakfast, lunch, dinner, snack
    var id: String { rawValue }
    var title: String {
        switch self {
        case .breakfast: "Frühstück"
        case .lunch: "Mittagessen"
        case .dinner: "Abendessen"
        case .snack: "Snacks"
        }
    }
    var icon: String {
        switch self {
        case .breakfast: "sunrise.fill"
        case .lunch: "sun.max.fill"
        case .dinner: "moon.stars.fill"
        case .snack: "carrot.fill"
        }
    }
}

enum Equipment: String, CaseIterable, Identifiable, Codable {
    case barbell, dumbbell, cable, machine, bodyweight, kettlebell, band, other
    var id: String { rawValue }

    /// Übliche Gewichtssteigerung in kg (0 = über Wiederholungen steigern).
    var increment: Double {
        switch self {
        case .barbell, .cable, .other: 2.5
        case .dumbbell: 2
        case .machine: 5
        case .kettlebell: 4
        case .bodyweight, .band: 0
        }
    }
    var title: String {
        switch self {
        case .barbell: "Langhantel"
        case .dumbbell: "Kurzhantel"
        case .cable: "Kabelzug"
        case .machine: "Maschine"
        case .bodyweight: "Körpergewicht"
        case .kettlebell: "Kettlebell"
        case .band: "Band"
        case .other: "Sonstiges"
        }
    }
}

enum MuscleRole: String, Codable {
    case primary, secondary
    /// Wie stark ein Satz für diesen Muskel zählt.
    var setWeight: Double { self == .primary ? 1.0 : 0.5 }
}

enum BodySide: String, Codable {
    case front, back
}

/// Die 17 Muskelregionen der Körperkarte.
enum Muscle: String, CaseIterable, Identifiable, Codable {
    case chest, frontDelts, sideDelts, rearDelts, biceps, triceps, forearms
    case abs, obliques, traps, lats, lowerBack, glutes, quads, hamstrings, adductors, calves

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chest: "Brust"
        case .frontDelts: "Vordere Schulter"
        case .sideDelts: "Seitliche Schulter"
        case .rearDelts: "Hintere Schulter"
        case .biceps: "Bizeps"
        case .triceps: "Trizeps"
        case .forearms: "Unterarme"
        case .abs: "Bauch"
        case .obliques: "Seitliche Bauchmuskeln"
        case .traps: "Trapez / oberer Rücken"
        case .lats: "Latissimus"
        case .lowerBack: "Unterer Rücken"
        case .glutes: "Gesäß"
        case .quads: "Quadrizeps"
        case .hamstrings: "Beinbeuger"
        case .adductors: "Adduktoren"
        case .calves: "Waden"
        }
    }

    var side: BodySide {
        switch self {
        case .chest, .frontDelts, .sideDelts, .biceps, .forearms, .abs, .obliques, .quads, .adductors: .front
        case .rearDelts, .triceps, .traps, .lats, .lowerBack, .glutes, .hamstrings, .calves: .back
        }
    }

    var isUpperBody: Bool {
        switch self {
        case .glutes, .quads, .hamstrings, .adductors, .calves: false
        default: true
        }
    }
}

enum PhotoPose: String, CaseIterable, Identifiable, Codable {
    case front, side, back
    var id: String { rawValue }
    var title: String {
        switch self {
        case .front: "Vorne"
        case .side: "Seitlich"
        case .back: "Hinten"
        }
    }
}

enum StreakType: String, CaseIterable, Codable {
    case week, plan, protein, water
    var title: String {
        switch self {
        case .week: "Wochen-Streak"
        case .plan: "Plan-Streak"
        case .protein: "Protein-Streak"
        case .water: "Wasser-Streak"
        }
    }
}

enum XPSource: String, Codable {
    case set, workout, personalRecord, goal, sleep
}

enum AchievementTier: Int, CaseIterable, Codable, Comparable {
    case none = 0, bronze, silver, gold, platinum
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    var title: String {
        switch self {
        case .none: "Offen"
        case .bronze: "Bronze"
        case .silver: "Silber"
        case .gold: "Gold"
        case .platinum: "Platin"
        }
    }
}

enum AppearanceSetting: String, CaseIterable, Identifiable {
    case system, dark, light
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "System"
        case .dark: "Dunkel"
        case .light: "Hell"
        }
    }
}
