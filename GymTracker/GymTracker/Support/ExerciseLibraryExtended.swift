import Foundation

// swiftlint:disable line_length
extension ExerciseLibrary {
    /// Weitere Übungen aus dem Fitnessstudio (v1.5) – Maschinen, Kabelzug, Multipresse, Varianten.
    static let extended: [Definition] = [
        // Brust
        Definition(key: "decline_bench_press", name: "Negativ-Bankdrücken", equipment: .barbell, pattern: .horizontalPush, primary: [.chest], secondary: [.triceps, .frontDelts], tip: "Bank leicht nach unten, Stange zur unteren Brust – betont den unteren Brustanteil."),
        Definition(key: "smith_bench_press", name: "Bankdrücken Multipresse", equipment: .machine, pattern: .horizontalPush, primary: [.chest], secondary: [.frontDelts, .triceps], tip: "Bank so stellen, dass die Stange über der unteren Brust läuft."),
        Definition(key: "smith_incline_press", name: "Schrägbankdrücken Multipresse", equipment: .machine, pattern: .inclinePush, primary: [.chest], secondary: [.frontDelts, .triceps], tip: "Bank auf 30°, Stange zur oberen Brust."),
        Definition(key: "landmine_press", name: "Landmine Press", equipment: .barbell, pattern: .inclinePush, primary: [.chest, .frontDelts], secondary: [.triceps], tip: "Stangenende in der Ecke, schräg nach vorn oben drücken."),
        Definition(key: "machine_dips", name: "Dip-Maschine", equipment: .machine, pattern: .horizontalPush, primary: [.chest, .triceps], secondary: [.frontDelts]),
        Definition(key: "assisted_dips", name: "Dips mit Unterstützung", equipment: .machine, pattern: .horizontalPush, primary: [.chest, .triceps], secondary: [.frontDelts], tip: "Mehr Gegengewicht = leichter. Ziel: Gegengewicht langsam verringern."),
        Definition(key: "incline_cable_fly", name: "Cable Flys von unten", equipment: .cable, pattern: .chestFly, primary: [.chest], secondary: [.frontDelts], compound: false, tip: "Griffe unten, Hände bogenförmig auf Kinnhöhe zusammenführen – obere Brust."),
        Definition(key: "high_cable_fly", name: "Cable Flys von oben", equipment: .cable, pattern: .chestFly, primary: [.chest], compound: false, tip: "Griffe oben, Hände Richtung Bauchnabel zusammenführen – untere Brust."),
        Definition(key: "incline_db_fly", name: "Fliegende Schrägbank", equipment: .dumbbell, pattern: .chestFly, primary: [.chest], secondary: [.frontDelts], compound: false),
        Definition(key: "band_chest_press", name: "Brustdrücken mit Band", equipment: .band, pattern: .horizontalPush, primary: [.chest], secondary: [.triceps, .frontDelts]),

        // Rücken
        Definition(key: "assisted_pull_up", name: "Klimmzüge mit Unterstützung", equipment: .machine, pattern: .verticalPull, primary: [.lats], secondary: [.biceps, .rearDelts], tip: "Gegengewicht wählen, mit dem 6–10 saubere Wiederholungen gehen."),
        Definition(key: "wide_grip_pulldown", name: "Latzug breit", equipment: .cable, pattern: .verticalPull, primary: [.lats], secondary: [.biceps, .rearDelts], tip: "Stange zur oberen Brust, Ellbogen nach unten außen."),
        Definition(key: "single_arm_pulldown", name: "Latzug einarmig", equipment: .cable, pattern: .verticalPull, primary: [.lats], secondary: [.biceps], compound: false),
        Definition(key: "machine_pulldown", name: "Latzug-Maschine", equipment: .machine, pattern: .verticalPull, primary: [.lats], secondary: [.biceps, .rearDelts]),
        Definition(key: "t_bar_row", name: "T-Bar-Rudern", equipment: .barbell, pattern: .horizontalPull, primary: [.lats, .traps], secondary: [.rearDelts, .biceps, .lowerBack], tip: "Rücken gerade, Griff zum Bauch ziehen."),
        Definition(key: "pendlay_row", name: "Pendlay Row", equipment: .barbell, pattern: .horizontalPull, primary: [.lats, .traps], secondary: [.rearDelts, .biceps, .lowerBack], tip: "Jede Wiederholung startet vom Boden, Oberkörper waagerecht."),
        Definition(key: "single_arm_cable_row", name: "Rudern einarmig am Kabel", equipment: .cable, pattern: .horizontalPull, primary: [.lats], secondary: [.rearDelts, .biceps]),
        Definition(key: "high_row_machine", name: "Rudern hoch (Maschine)", equipment: .machine, pattern: .horizontalPull, primary: [.lats, .traps], secondary: [.rearDelts, .biceps]),
        Definition(key: "wide_cable_row", name: "Rudern breit am Kabel", equipment: .cable, pattern: .horizontalPull, primary: [.traps, .rearDelts], secondary: [.lats, .biceps], tip: "Breiter Griff, Ellbogen hoch – trifft den oberen Rücken."),
        Definition(key: "band_row", name: "Rudern mit Band", equipment: .band, pattern: .horizontalPull, primary: [.lats], secondary: [.rearDelts, .biceps]),
        Definition(key: "machine_pullover", name: "Pullover-Maschine", equipment: .machine, pattern: .pullover, primary: [.lats], compound: false),
        Definition(key: "cable_shrug", name: "Shrugs am Kabel", equipment: .cable, pattern: .shrug, primary: [.traps], compound: false),
        Definition(key: "smith_shrug", name: "Shrugs Multipresse", equipment: .machine, pattern: .shrug, primary: [.traps], compound: false),
        Definition(key: "rack_pull", name: "Rack Pulls", equipment: .barbell, pattern: .hinge, primary: [.lowerBack, .traps], secondary: [.glutes, .hamstrings, .forearms], tip: "Kreuzheben ab Kniehöhe aus dem Rack."),
        Definition(key: "good_morning", name: "Good Mornings", equipment: .barbell, pattern: .hinge, primary: [.hamstrings, .lowerBack], secondary: [.glutes], tip: "Leichtes Gewicht, Hüfte nach hinten schieben, Rücken gerade."),
        Definition(key: "hyperextension_45", name: "Hyperextensions 45°", equipment: .bodyweight, pattern: .lowerBack, primary: [.lowerBack], secondary: [.glutes, .hamstrings], compound: false),

        // Schultern
        Definition(key: "smith_shoulder_press", name: "Schulterdrücken Multipresse", equipment: .machine, pattern: .verticalPush, primary: [.frontDelts], secondary: [.sideDelts, .triceps]),
        Definition(key: "push_press", name: "Push Press", equipment: .barbell, pattern: .verticalPush, primary: [.frontDelts], secondary: [.triceps, .quads, .sideDelts], tip: "Schwung aus den Beinen, dann über Kopf drücken."),
        Definition(key: "seated_db_press", name: "Schulterdrücken sitzend Kurzhantel", equipment: .dumbbell, pattern: .verticalPush, primary: [.frontDelts], secondary: [.sideDelts, .triceps]),
        Definition(key: "front_raise", name: "Frontheben", equipment: .dumbbell, pattern: .frontRaise, primary: [.frontDelts], compound: false),
        Definition(key: "cable_front_raise", name: "Frontheben am Kabel", equipment: .cable, pattern: .frontRaise, primary: [.frontDelts], compound: false),
        Definition(key: "plate_front_raise", name: "Frontheben mit Hantelscheibe", equipment: .other, pattern: .frontRaise, primary: [.frontDelts], compound: false),
        Definition(key: "upright_row", name: "Aufrechtes Rudern", equipment: .barbell, pattern: .lateralRaise, primary: [.sideDelts, .traps], secondary: [.biceps], tip: "Griff schulterbreit, Ellbogen nur bis Schulterhöhe."),
        Definition(key: "cable_upright_row", name: "Aufrechtes Rudern am Kabel", equipment: .cable, pattern: .lateralRaise, primary: [.sideDelts, .traps], secondary: [.biceps]),
        Definition(key: "seated_lateral_raise", name: "Seitheben sitzend", equipment: .dumbbell, pattern: .lateralRaise, primary: [.sideDelts], compound: false),
        Definition(key: "cable_rear_delt_fly", name: "Reverse Flys am Kabel", equipment: .cable, pattern: .rearDelt, primary: [.rearDelts], secondary: [.traps], compound: false),
        Definition(key: "db_rear_delt_row", name: "Rudern für hintere Schulter", equipment: .dumbbell, pattern: .rearDelt, primary: [.rearDelts], secondary: [.traps], compound: false, tip: "Ellbogen weit nach außen, zur Brusthöhe ziehen."),

        // Arme
        Definition(key: "ez_curl", name: "SZ-Curls", equipment: .barbell, pattern: .biceps, primary: [.biceps], secondary: [.forearms], compound: false),
        Definition(key: "concentration_curl", name: "Konzentrationscurls", equipment: .dumbbell, pattern: .biceps, primary: [.biceps], compound: false),
        Definition(key: "spider_curl", name: "Spider Curls", equipment: .dumbbell, pattern: .biceps, primary: [.biceps], compound: false, tip: "Bauch auf der Schrägbank, Arme hängen senkrecht."),
        Definition(key: "bayesian_curl", name: "Bayesian Curls (Kabel)", equipment: .cable, pattern: .biceps, primary: [.biceps], compound: false, tip: "Rücken zum Kabelzug, Arm hinter dem Körper – starke Dehnung."),
        Definition(key: "rope_hammer_curl", name: "Hammercurls am Seil", equipment: .cable, pattern: .biceps, primary: [.biceps, .forearms], compound: false),
        Definition(key: "machine_curl", name: "Bizeps-Maschine", equipment: .machine, pattern: .biceps, primary: [.biceps], compound: false),
        Definition(key: "reverse_curl", name: "Reverse Curls", equipment: .barbell, pattern: .forearm, primary: [.forearms], secondary: [.biceps], compound: false),
        Definition(key: "rope_pushdown", name: "Trizeps am Seil", equipment: .cable, pattern: .triceps, primary: [.triceps], compound: false, tip: "Ellbogen am Körper, unten das Seil auseinanderziehen."),
        Definition(key: "single_arm_pushdown", name: "Trizeps einarmig am Kabel", equipment: .cable, pattern: .triceps, primary: [.triceps], compound: false),
        Definition(key: "kickback", name: "Trizeps-Kickbacks", equipment: .dumbbell, pattern: .triceps, primary: [.triceps], compound: false),
        Definition(key: "db_skull_crusher", name: "French Press Kurzhantel", equipment: .dumbbell, pattern: .triceps, primary: [.triceps], compound: false),
        Definition(key: "machine_triceps", name: "Trizeps-Maschine", equipment: .machine, pattern: .triceps, primary: [.triceps], compound: false),
        Definition(key: "reverse_wrist_curl", name: "Unterarmcurls Obergriff", equipment: .dumbbell, pattern: .forearm, primary: [.forearms], compound: false),
        Definition(key: "farmers_walk", name: "Farmer's Walk", equipment: .dumbbell, pattern: .carry, primary: [.forearms, .traps], secondary: [.abs, .glutes], timed: true, tip: "Schwere Kurzhanteln, aufrecht gehen. Zeit in Sekunden."),
        Definition(key: "dead_hang", name: "Hängen an der Stange", equipment: .bodyweight, pattern: .carry, primary: [.forearms], secondary: [.lats], compound: false, timed: true, tip: "Locker hängen, Schultern aktiv. Zeit in Sekunden."),

        // Beine
        Definition(key: "smith_squat", name: "Kniebeuge Multipresse", equipment: .machine, pattern: .squat, primary: [.quads, .glutes], secondary: [.adductors]),
        Definition(key: "pendulum_squat", name: "Pendel-Kniebeuge", equipment: .machine, pattern: .squat, primary: [.quads], secondary: [.glutes]),
        Definition(key: "walking_lunges", name: "Ausfallschritte gehend", equipment: .dumbbell, pattern: .lunge, primary: [.quads, .glutes], secondary: [.adductors, .hamstrings]),
        Definition(key: "smith_split_squat", name: "Split Squats Multipresse", equipment: .machine, pattern: .lunge, primary: [.quads, .glutes]),
        Definition(key: "sumo_deadlift", name: "Sumo-Kreuzheben", equipment: .barbell, pattern: .hinge, primary: [.glutes, .adductors], secondary: [.quads, .hamstrings, .lowerBack], tip: "Weiter Stand, Fußspitzen nach außen, Griff innen."),
        Definition(key: "trap_bar_deadlift", name: "Kreuzheben Trap Bar", equipment: .barbell, pattern: .hinge, primary: [.glutes, .quads], secondary: [.hamstrings, .lowerBack, .traps]),
        Definition(key: "seated_leg_curl", name: "Beinbeuger sitzend", equipment: .machine, pattern: .legCurl, primary: [.hamstrings], compound: false),
        Definition(key: "lying_leg_curl", name: "Beinbeuger liegend", equipment: .machine, pattern: .legCurl, primary: [.hamstrings], compound: false),
        Definition(key: "single_leg_extension", name: "Beinstrecker einbeinig", equipment: .machine, pattern: .kneeExtension, primary: [.quads], compound: false),
        Definition(key: "machine_hip_thrust", name: "Hip-Thrust-Maschine", equipment: .machine, pattern: .glute, primary: [.glutes], secondary: [.hamstrings]),
        Definition(key: "cable_kickback", name: "Glute Kickbacks am Kabel", equipment: .cable, pattern: .glute, primary: [.glutes], compound: false),
        Definition(key: "machine_kickback", name: "Gesäß-Maschine (Kickback)", equipment: .machine, pattern: .glute, primary: [.glutes], compound: false),
        Definition(key: "cable_pull_through", name: "Cable Pull-Through", equipment: .cable, pattern: .hinge, primary: [.glutes, .hamstrings], secondary: [.lowerBack]),
        Definition(key: "cable_abduction", name: "Abduktion am Kabel", equipment: .cable, pattern: .glute, primary: [.glutes], compound: false),
        Definition(key: "leg_press_calf_raise", name: "Wadenheben an der Beinpresse", equipment: .machine, pattern: .calf, primary: [.calves], compound: false),
        Definition(key: "smith_calf_raise", name: "Wadenheben Multipresse", equipment: .machine, pattern: .calf, primary: [.calves], compound: false),
        Definition(key: "jump_squat", name: "Sprungkniebeugen", equipment: .bodyweight, pattern: .squat, primary: [.quads, .glutes], secondary: [.calves]),
        Definition(key: "box_jump", name: "Box Jumps", equipment: .bodyweight, pattern: .squat, primary: [.quads, .glutes], secondary: [.calves]),
        Definition(key: "wall_sit", name: "Wandsitzen", equipment: .bodyweight, pattern: .squat, primary: [.quads], compound: false, timed: true),

        // Bauch
        Definition(key: "machine_crunch", name: "Bauchmaschine", equipment: .machine, pattern: .core, primary: [.abs], compound: false),
        Definition(key: "decline_crunch", name: "Crunches Negativbank", equipment: .bodyweight, pattern: .core, primary: [.abs], compound: false),
        Definition(key: "captains_chair", name: "Knieheben an der Dip-Station", equipment: .bodyweight, pattern: .core, primary: [.abs], secondary: [.obliques], compound: false),
        Definition(key: "lying_leg_raise", name: "Beinheben liegend", equipment: .bodyweight, pattern: .core, primary: [.abs], compound: false),
        Definition(key: "bicycle_crunch", name: "Fahrrad-Crunches", equipment: .bodyweight, pattern: .core, primary: [.abs, .obliques], compound: false),
        Definition(key: "v_up", name: "V-Ups", equipment: .bodyweight, pattern: .core, primary: [.abs], compound: false),
        Definition(key: "cable_woodchop", name: "Holzhacker am Kabel", equipment: .cable, pattern: .core, primary: [.obliques], secondary: [.abs], compound: false),
        Definition(key: "db_side_bend", name: "Seitbeugen Kurzhantel", equipment: .dumbbell, pattern: .core, primary: [.obliques], compound: false),
        Definition(key: "hollow_hold", name: "Hollow Hold", equipment: .bodyweight, pattern: .core, primary: [.abs], compound: false, timed: true),
        Definition(key: "mountain_climber", name: "Mountain Climbers", equipment: .bodyweight, pattern: .core, primary: [.abs], secondary: [.quads, .frontDelts], compound: false, timed: true),

        // Ganzkörper & Kondition
        Definition(key: "burpee", name: "Burpees", equipment: .bodyweight, pattern: .conditioning, primary: [.quads, .chest], secondary: [.frontDelts, .abs, .triceps]),
        Definition(key: "thruster", name: "Thruster", equipment: .barbell, pattern: .conditioning, primary: [.quads, .frontDelts], secondary: [.glutes, .triceps]),
        Definition(key: "kb_clean_press", name: "Kettlebell Clean & Press", equipment: .kettlebell, pattern: .conditioning, primary: [.frontDelts, .glutes], secondary: [.triceps, .hamstrings, .forearms]),
        Definition(key: "kb_goblet_squat", name: "Goblet Squat Kettlebell", equipment: .kettlebell, pattern: .squat, primary: [.quads, .glutes], secondary: [.abs]),
        Definition(key: "battle_ropes", name: "Battle Ropes", equipment: .other, pattern: .conditioning, primary: [.frontDelts], secondary: [.abs, .forearms], timed: true),
        Definition(key: "sled_push", name: "Schlitten schieben", equipment: .other, pattern: .conditioning, primary: [.quads, .glutes], secondary: [.calves], timed: true)
    ]
}
// swiftlint:enable line_length
