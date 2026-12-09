import Foundation
import SwiftData

/// Bewegungsmuster – Grundlage für den automatischen Plan.
enum MovementPattern: String, CaseIterable {
    case horizontalPush, inclinePush, verticalPush, chestFly
    case horizontalPull, verticalPull, pullover, shrug
    case squat, hinge, lunge, kneeExtension, legCurl, glute, adductor, calf, lowerBack
    case lateralRaise, rearDelt
    case biceps, triceps, forearm
    case core
    /// Nur für die Bibliothek (nicht im Plan-Generator): Frontheben, Tragen, Ganzkörper/Kondition.
    case frontRaise, carry, conditioning
}

/// Mitgelieferte Übungsbibliothek: `core` (~97, Grundlage des Plan-Generators) + `extended` (weitere Studio-Übungen).
enum ExerciseLibrary {
    struct Definition {
        let key: String
        let name: String
        let equipment: Equipment
        let pattern: MovementPattern
        let primary: [Muscle]
        var secondary: [Muscle] = []
        var compound = true
        var timed = false
        var tip = ""
    }

    // swiftlint:disable line_length
    static let core: [Definition] = [
        // Brust
        Definition(key: "bench_press", name: "Bankdrücken", equipment: .barbell, pattern: .horizontalPush, primary: [.chest], secondary: [.frontDelts, .triceps], tip: "Schulterblätter zusammen, Füße fest am Boden, Stange zur unteren Brust."),
        Definition(key: "db_bench_press", name: "Bankdrücken Kurzhantel", equipment: .dumbbell, pattern: .horizontalPush, primary: [.chest], secondary: [.frontDelts, .triceps], tip: "Hanteln kontrolliert tief ablassen, Ellbogen ca. 45° vom Körper."),
        Definition(key: "machine_chest_press", name: "Brustpresse", equipment: .machine, pattern: .horizontalPush, primary: [.chest], secondary: [.frontDelts, .triceps], tip: "Griffe auf Brusthöhe einstellen, Brust raus."),
        Definition(key: "push_up", name: "Liegestütze", equipment: .bodyweight, pattern: .horizontalPush, primary: [.chest], secondary: [.frontDelts, .triceps, .abs], tip: "Körper bleibt ein Brett, Brust bis knapp über den Boden."),
        Definition(key: "dips", name: "Dips", equipment: .bodyweight, pattern: .horizontalPush, primary: [.chest, .triceps], secondary: [.frontDelts], tip: "Leicht nach vorn lehnen für mehr Brust, nur so tief wie schmerzfrei."),
        Definition(key: "incline_bench_press", name: "Schrägbankdrücken Langhantel", equipment: .barbell, pattern: .inclinePush, primary: [.chest], secondary: [.frontDelts, .triceps], tip: "Bank auf ca. 30°, Stange zur oberen Brust."),
        Definition(key: "incline_db_press", name: "Schrägbankdrücken Kurzhantel", equipment: .dumbbell, pattern: .inclinePush, primary: [.chest], secondary: [.frontDelts, .triceps], tip: "Bank auf 30°, oben die Hanteln nicht zusammenschlagen."),
        Definition(key: "incline_machine_press", name: "Schrägbank-Brustpresse", equipment: .machine, pattern: .inclinePush, primary: [.chest], secondary: [.frontDelts, .triceps]),
        Definition(key: "decline_push_up", name: "Liegestütze Füße erhöht", equipment: .bodyweight, pattern: .inclinePush, primary: [.chest], secondary: [.frontDelts, .triceps], tip: "Füße auf Stuhl oder Bank – trifft die obere Brust."),
        Definition(key: "cable_fly", name: "Cable Flys", equipment: .cable, pattern: .chestFly, primary: [.chest], secondary: [.frontDelts], compound: false, tip: "Leicht gebeugte Arme, Hände vor der Brust zusammenführen."),
        Definition(key: "pec_deck", name: "Butterfly-Maschine", equipment: .machine, pattern: .chestFly, primary: [.chest], compound: false),
        Definition(key: "db_fly", name: "Fliegende Kurzhantel", equipment: .dumbbell, pattern: .chestFly, primary: [.chest], secondary: [.frontDelts], compound: false, tip: "Nur so weit öffnen, bis die Brust gut gedehnt ist."),

        // Rücken
        Definition(key: "pull_up", name: "Klimmzüge", equipment: .bodyweight, pattern: .verticalPull, primary: [.lats], secondary: [.biceps, .rearDelts], tip: "Aus dem ganzen Hang, Brust zur Stange. Zu schwer? Band zur Hilfe."),
        Definition(key: "lat_pulldown", name: "Latzug", equipment: .cable, pattern: .verticalPull, primary: [.lats], secondary: [.biceps, .rearDelts], tip: "Stange zur oberen Brust, Ellbogen nach unten führen."),
        Definition(key: "chin_up", name: "Klimmzüge Untergriff", equipment: .bodyweight, pattern: .verticalPull, primary: [.lats, .biceps], secondary: [.rearDelts]),
        Definition(key: "close_grip_pulldown", name: "Latzug eng", equipment: .cable, pattern: .verticalPull, primary: [.lats], secondary: [.biceps]),
        Definition(key: "band_pulldown", name: "Latzug mit Band", equipment: .band, pattern: .verticalPull, primary: [.lats], secondary: [.biceps]),
        Definition(key: "cable_row", name: "Rudern am Kabel", equipment: .cable, pattern: .horizontalPull, primary: [.lats, .traps], secondary: [.biceps, .rearDelts], tip: "Aufrecht sitzen, Griff zum Bauch, Schulterblätter zusammen."),
        Definition(key: "db_row", name: "Kurzhantelrudern einarmig", equipment: .dumbbell, pattern: .horizontalPull, primary: [.lats, .traps], secondary: [.biceps, .rearDelts], tip: "Rücken gerade, Hantel Richtung Hüfte ziehen."),
        Definition(key: "barbell_row", name: "Langhantelrudern", equipment: .barbell, pattern: .horizontalPull, primary: [.lats, .traps], secondary: [.biceps, .rearDelts, .lowerBack], tip: "Oberkörper ca. 45° vorgebeugt, Stange zum Bauchnabel."),
        Definition(key: "machine_row", name: "Rudermaschine", equipment: .machine, pattern: .horizontalPull, primary: [.lats, .traps], secondary: [.biceps, .rearDelts]),
        Definition(key: "inverted_row", name: "Australian Pull-ups", equipment: .bodyweight, pattern: .horizontalPull, primary: [.lats, .traps], secondary: [.biceps, .rearDelts], tip: "Unter Tisch oder tiefer Stange, Körper gerade halten."),
        Definition(key: "chest_supported_row", name: "Rudern auf der Schrägbank", equipment: .dumbbell, pattern: .horizontalPull, primary: [.traps, .lats], secondary: [.rearDelts, .biceps]),
        Definition(key: "straight_arm_pulldown", name: "Überzüge am Kabel", equipment: .cable, pattern: .pullover, primary: [.lats], compound: false, tip: "Arme fast gestreckt, Stange in einem Bogen zu den Oberschenkeln."),
        Definition(key: "db_pullover", name: "Überzüge Kurzhantel", equipment: .dumbbell, pattern: .pullover, primary: [.lats], secondary: [.chest], compound: false),
        Definition(key: "db_shrug", name: "Shrugs Kurzhantel", equipment: .dumbbell, pattern: .shrug, primary: [.traps], compound: false, tip: "Schultern gerade nach oben ziehen, nicht kreisen."),
        Definition(key: "barbell_shrug", name: "Shrugs Langhantel", equipment: .barbell, pattern: .shrug, primary: [.traps], secondary: [.forearms], compound: false),

        // Schultern
        Definition(key: "overhead_press", name: "Schulterdrücken Langhantel", equipment: .barbell, pattern: .verticalPush, primary: [.frontDelts], secondary: [.sideDelts, .triceps], tip: "Bauch und Po fest, Stange in gerader Linie über den Kopf."),
        Definition(key: "db_shoulder_press", name: "Schulterdrücken Kurzhantel", equipment: .dumbbell, pattern: .verticalPush, primary: [.frontDelts], secondary: [.sideDelts, .triceps], tip: "Im Sitzen mit Lehne, Hanteln bis auf Ohrhöhe ablassen."),
        Definition(key: "machine_shoulder_press", name: "Schulterpresse", equipment: .machine, pattern: .verticalPush, primary: [.frontDelts], secondary: [.sideDelts, .triceps]),
        Definition(key: "arnold_press", name: "Arnold Press", equipment: .dumbbell, pattern: .verticalPush, primary: [.frontDelts, .sideDelts], secondary: [.triceps]),
        Definition(key: "pike_push_up", name: "Pike Push-ups", equipment: .bodyweight, pattern: .verticalPush, primary: [.frontDelts], secondary: [.triceps, .sideDelts], tip: "Po hoch (umgedrehtes V), Kopf zwischen die Hände senken."),
        Definition(key: "lateral_raise", name: "Seitheben", equipment: .dumbbell, pattern: .lateralRaise, primary: [.sideDelts], compound: false, tip: "Leicht vorgebeugt, Arme bis Schulterhöhe, kein Schwung."),
        Definition(key: "cable_lateral_raise", name: "Seitheben am Kabel", equipment: .cable, pattern: .lateralRaise, primary: [.sideDelts], compound: false),
        Definition(key: "machine_lateral_raise", name: "Seitheben Maschine", equipment: .machine, pattern: .lateralRaise, primary: [.sideDelts], compound: false),
        Definition(key: "band_lateral_raise", name: "Seitheben mit Band", equipment: .band, pattern: .lateralRaise, primary: [.sideDelts], compound: false),
        Definition(key: "face_pull", name: "Face Pulls", equipment: .cable, pattern: .rearDelt, primary: [.rearDelts], secondary: [.traps], compound: false, tip: "Seil zur Stirn ziehen, Hände nach außen drehen."),
        Definition(key: "reverse_fly", name: "Reverse Flys Kurzhantel", equipment: .dumbbell, pattern: .rearDelt, primary: [.rearDelts], secondary: [.traps], compound: false, tip: "Vorgebeugt, Arme seitlich heben, Schulterblätter zusammen."),
        Definition(key: "reverse_pec_deck", name: "Reverse Butterfly", equipment: .machine, pattern: .rearDelt, primary: [.rearDelts], secondary: [.traps], compound: false),
        Definition(key: "band_pull_apart", name: "Band Pull-Aparts", equipment: .band, pattern: .rearDelt, primary: [.rearDelts], secondary: [.traps], compound: false),
        Definition(key: "prone_y_raise", name: "Y-Raises auf dem Boden", equipment: .bodyweight, pattern: .rearDelt, primary: [.rearDelts, .traps], compound: false),

        // Arme
        Definition(key: "biceps_curl", name: "Bizepscurls", equipment: .dumbbell, pattern: .biceps, primary: [.biceps], secondary: [.forearms], compound: false, tip: "Ellbogen bleiben am Körper, langsam ablassen."),
        Definition(key: "barbell_curl", name: "Langhantel-Curls", equipment: .barbell, pattern: .biceps, primary: [.biceps], secondary: [.forearms], compound: false),
        Definition(key: "cable_curl", name: "Bizepscurls am Kabel", equipment: .cable, pattern: .biceps, primary: [.biceps], compound: false),
        Definition(key: "hammer_curl", name: "Hammercurls", equipment: .dumbbell, pattern: .biceps, primary: [.biceps, .forearms], compound: false),
        Definition(key: "incline_curl", name: "Schrägbank-Curls", equipment: .dumbbell, pattern: .biceps, primary: [.biceps], compound: false),
        Definition(key: "preacher_curl", name: "Scottcurls", equipment: .machine, pattern: .biceps, primary: [.biceps], compound: false),
        Definition(key: "band_curl", name: "Bizepscurls mit Band", equipment: .band, pattern: .biceps, primary: [.biceps], compound: false),
        Definition(key: "triceps_pushdown", name: "Trizeps am Kabel", equipment: .cable, pattern: .triceps, primary: [.triceps], compound: false, tip: "Ellbogen fixiert, unten ganz durchstrecken."),
        Definition(key: "overhead_cable_extension", name: "Trizepsdrücken über Kopf (Kabel)", equipment: .cable, pattern: .triceps, primary: [.triceps], compound: false),
        Definition(key: "db_overhead_extension", name: "Trizepsdrücken über Kopf", equipment: .dumbbell, pattern: .triceps, primary: [.triceps], compound: false, tip: "Hantel hinter dem Kopf ablassen, Ellbogen zeigen nach vorn."),
        Definition(key: "skull_crusher", name: "French Press", equipment: .barbell, pattern: .triceps, primary: [.triceps], compound: false),
        Definition(key: "close_grip_bench", name: "Enges Bankdrücken", equipment: .barbell, pattern: .triceps, primary: [.triceps], secondary: [.chest, .frontDelts]),
        Definition(key: "diamond_push_up", name: "Enge Liegestütze", equipment: .bodyweight, pattern: .triceps, primary: [.triceps], secondary: [.chest], tip: "Hände unter der Brust eng zusammen."),
        Definition(key: "bench_dip", name: "Dips an der Bank", equipment: .bodyweight, pattern: .triceps, primary: [.triceps], secondary: [.frontDelts], compound: false),
        Definition(key: "wrist_curl", name: "Unterarmcurls", equipment: .dumbbell, pattern: .forearm, primary: [.forearms], compound: false),

        // Beine
        Definition(key: "squat", name: "Kniebeuge", equipment: .barbell, pattern: .squat, primary: [.quads, .glutes], secondary: [.adductors, .lowerBack], tip: "Knie in Richtung Zehen, Rücken neutral, mindestens bis parallel."),
        Definition(key: "leg_press", name: "Beinpresse", equipment: .machine, pattern: .squat, primary: [.quads], secondary: [.glutes, .adductors], tip: "Unterer Rücken bleibt am Polster, Knie nicht ganz durchstrecken."),
        Definition(key: "goblet_squat", name: "Goblet Squat", equipment: .dumbbell, pattern: .squat, primary: [.quads, .glutes], secondary: [.adductors, .abs], tip: "Hantel vor der Brust, aufrecht tief in die Hocke."),
        Definition(key: "hack_squat", name: "Hackenschmidt-Kniebeuge", equipment: .machine, pattern: .squat, primary: [.quads], secondary: [.glutes]),
        Definition(key: "front_squat", name: "Frontkniebeuge", equipment: .barbell, pattern: .squat, primary: [.quads], secondary: [.glutes, .abs]),
        Definition(key: "bodyweight_squat", name: "Kniebeuge ohne Gewicht", equipment: .bodyweight, pattern: .squat, primary: [.quads, .glutes], secondary: [.adductors]),
        Definition(key: "romanian_deadlift", name: "Rumänisches Kreuzheben", equipment: .barbell, pattern: .hinge, primary: [.hamstrings, .glutes], secondary: [.lowerBack], tip: "Hüfte nach hinten schieben, Stange nah an den Beinen, Rücken gerade."),
        Definition(key: "db_romanian_deadlift", name: "Rumänisches Kreuzheben Kurzhantel", equipment: .dumbbell, pattern: .hinge, primary: [.hamstrings, .glutes], secondary: [.lowerBack]),
        Definition(key: "deadlift", name: "Kreuzheben", equipment: .barbell, pattern: .hinge, primary: [.hamstrings, .glutes, .lowerBack], secondary: [.traps, .quads, .forearms], tip: "Stange über der Fußmitte, Rücken gerade, mit den Beinen hochdrücken."),
        Definition(key: "kb_swing", name: "Kettlebell Swings", equipment: .kettlebell, pattern: .hinge, primary: [.glutes, .hamstrings], secondary: [.lowerBack, .abs]),
        Definition(key: "single_leg_rdl", name: "Einbeiniges Kreuzheben", equipment: .bodyweight, pattern: .hinge, primary: [.hamstrings, .glutes], secondary: [.lowerBack]),
        Definition(key: "bulgarian_split_squat", name: "Bulgarische Kniebeuge", equipment: .dumbbell, pattern: .lunge, primary: [.quads, .glutes], secondary: [.adductors], tip: "Hinterer Fuß auf der Bank, vorderes Knie über dem Fuß."),
        Definition(key: "lunges", name: "Ausfallschritte", equipment: .dumbbell, pattern: .lunge, primary: [.quads, .glutes], secondary: [.adductors, .hamstrings]),
        Definition(key: "reverse_lunge", name: "Ausfallschritte rückwärts", equipment: .bodyweight, pattern: .lunge, primary: [.quads, .glutes], secondary: [.hamstrings]),
        Definition(key: "step_up", name: "Step-ups", equipment: .dumbbell, pattern: .lunge, primary: [.quads, .glutes]),
        Definition(key: "leg_extension", name: "Beinstrecker", equipment: .machine, pattern: .kneeExtension, primary: [.quads], compound: false, tip: "Oben kurz halten, langsam ablassen."),
        Definition(key: "sissy_squat", name: "Sissy Squats", equipment: .bodyweight, pattern: .kneeExtension, primary: [.quads], compound: false),
        Definition(key: "leg_curl", name: "Beinbeuger-Maschine", equipment: .machine, pattern: .legCurl, primary: [.hamstrings], compound: false, tip: "Hüfte bleibt am Polster, Fersen zum Po."),
        Definition(key: "nordic_curl", name: "Nordic Curls", equipment: .bodyweight, pattern: .legCurl, primary: [.hamstrings], compound: false, tip: "Füße fixieren, Oberkörper langsam nach vorn sinken lassen."),
        Definition(key: "slider_leg_curl", name: "Beinbeuger mit Handtuch", equipment: .bodyweight, pattern: .legCurl, primary: [.hamstrings], secondary: [.glutes], compound: false),
        Definition(key: "hip_thrust", name: "Hip Thrust", equipment: .barbell, pattern: .glute, primary: [.glutes], secondary: [.hamstrings], tip: "Schultern auf der Bank, oben Po fest anspannen."),
        Definition(key: "db_hip_thrust", name: "Hip Thrust Kurzhantel", equipment: .dumbbell, pattern: .glute, primary: [.glutes], secondary: [.hamstrings]),
        Definition(key: "glute_bridge", name: "Glute Bridge", equipment: .bodyweight, pattern: .glute, primary: [.glutes], secondary: [.hamstrings]),
        Definition(key: "hip_abduction", name: "Abduktoren-Maschine", equipment: .machine, pattern: .glute, primary: [.glutes], compound: false),
        Definition(key: "hip_adduction", name: "Adduktoren-Maschine", equipment: .machine, pattern: .adductor, primary: [.adductors], compound: false),
        Definition(key: "copenhagen_plank", name: "Copenhagen Plank", equipment: .bodyweight, pattern: .adductor, primary: [.adductors], secondary: [.obliques], compound: false, timed: true),
        Definition(key: "calf_raise", name: "Wadenheben", equipment: .machine, pattern: .calf, primary: [.calves], compound: false, tip: "Ganz runter in die Dehnung, oben kurz halten."),
        Definition(key: "seated_calf_raise", name: "Wadenheben sitzend", equipment: .machine, pattern: .calf, primary: [.calves], compound: false),
        Definition(key: "db_calf_raise", name: "Wadenheben Kurzhantel", equipment: .dumbbell, pattern: .calf, primary: [.calves], compound: false),
        Definition(key: "single_leg_calf_raise", name: "Wadenheben einbeinig", equipment: .bodyweight, pattern: .calf, primary: [.calves], compound: false, tip: "Auf einer Stufe, an der Wand festhalten."),
        Definition(key: "back_extension", name: "Rückenstrecker", equipment: .machine, pattern: .lowerBack, primary: [.lowerBack], secondary: [.glutes, .hamstrings], compound: false),
        Definition(key: "superman", name: "Superman", equipment: .bodyweight, pattern: .lowerBack, primary: [.lowerBack], secondary: [.glutes], compound: false),

        // Bauch
        Definition(key: "plank", name: "Unterarmstütz", equipment: .bodyweight, pattern: .core, primary: [.abs], secondary: [.obliques], compound: false, timed: true, tip: "Po nicht hochstrecken, Bauch und Po fest."),
        Definition(key: "cable_crunch", name: "Kabel-Crunches", equipment: .cable, pattern: .core, primary: [.abs], compound: false),
        Definition(key: "hanging_leg_raise", name: "Beinheben hängend", equipment: .bodyweight, pattern: .core, primary: [.abs], secondary: [.obliques, .forearms], compound: false),
        Definition(key: "crunch", name: "Crunches", equipment: .bodyweight, pattern: .core, primary: [.abs], compound: false),
        Definition(key: "dead_bug", name: "Dead Bug", equipment: .bodyweight, pattern: .core, primary: [.abs], compound: false),
        Definition(key: "russian_twist", name: "Russian Twists", equipment: .bodyweight, pattern: .core, primary: [.obliques], secondary: [.abs], compound: false),
        Definition(key: "side_plank", name: "Seitstütz", equipment: .bodyweight, pattern: .core, primary: [.obliques], secondary: [.abs], compound: false, timed: true),
        Definition(key: "pallof_press", name: "Pallof Press", equipment: .cable, pattern: .core, primary: [.obliques], secondary: [.abs], compound: false),
        Definition(key: "ab_wheel", name: "Ab-Roller", equipment: .other, pattern: .core, primary: [.abs], secondary: [.lats], compound: false)
    ]
    // swiftlint:enable line_length

    static let all: [Definition] = core + extended

    static let byKey: [String: Definition] = Dictionary(all.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })

    /// Übungen für ein Muster, die mit der vorhandenen Ausrüstung gehen (Reihenfolge = Vorliebe).
    static func candidates(for pattern: MovementPattern, equipment: Set<Equipment>) -> [Definition] {
        // Nur `core`: So bleiben automatisch erzeugte Pläne gleich, die Erweiterung ist zum Selbst-Auswählen.
        core.filter { $0.pattern == pattern && equipment.contains($0.equipment) }
    }

    /// Legt fehlende Übungen an und aktualisiert Namen/Hinweise der mitgelieferten.
    @MainActor
    @discardableResult
    static func seed(_ context: ModelContext) -> [String: Exercise] {
        let existing = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        var byKey: [String: Exercise] = [:]
        for exercise in existing where !exercise.key.isEmpty {
            byKey[exercise.key] = exercise
        }
        for definition in all {
            if let exercise = byKey[definition.key] {
                guard !exercise.isCustom else { continue }
                exercise.name = definition.name
                exercise.instructions = definition.tip
                exercise.isTimed = definition.timed
                exercise.isCompound = definition.compound
                exercise.equipmentRaw = definition.equipment.rawValue
                continue
            }
            let exercise = Exercise(key: definition.key, name: definition.name, equipment: definition.equipment,
                                    isCompound: definition.compound, instructions: definition.tip)
            exercise.isTimed = definition.timed
            context.insert(exercise)
            exercise.muscles = definition.primary.map { ExerciseMuscle(muscle: $0, role: .primary) }
                + definition.secondary.map { ExerciseMuscle(muscle: $0, role: .secondary) }
            byKey[definition.key] = exercise
        }
        try? context.save()
        return byKey
    }
}
