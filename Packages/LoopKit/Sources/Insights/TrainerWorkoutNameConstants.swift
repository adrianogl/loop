import Foundation

enum TrainerWorkoutNameConstants {
    static let sessionPrefix = "treino de "
    static let articles: [TrainerNameForm: String] = [.masculine: "o", .feminine: "a", .masculinePlural: "os", .femininePlural: "as"]
    static let indefiniteArticles: [TrainerNameForm: String] = [.masculine: "um", .feminine: "uma", .masculinePlural: "uns", .femininePlural: "umas"]
    static let ofPrefix = "d"
    static let titleLocale = Locale(identifier: "pt_BR")

    static let threshold = TrainerWorkoutName(short: "Limiar")
    static let referencePace = TrainerWorkoutName(short: "Ritmo específico")
    static let racePace = TrainerWorkoutName(short: "Ritmo de prova")
    static let tempo = TrainerWorkoutName(short: "Tempo", inline: sessionPrefix + "tempo", label: "tempo")
    static let progressiveThreshold = TrainerWorkoutName(short: "Limiar progressivo")
    static let goalPace = TrainerWorkoutName(short: "Pace-alvo", session: sessionPrefix + "pace-alvo")
    static let hills = TrainerWorkoutName(short: TrainerEngineText.hillsTitle, form: .femininePlural, hasPaceTarget: false)
    static let shortReps = TrainerWorkoutName(short: "Tiros curtos", form: .masculinePlural)
    static let vo2max = TrainerWorkoutName(short: "VO2", title: "VO2 máx", inline: "VO2")
    static let long = TrainerWorkoutName(short: "Longão")
    static let fartlek = TrainerWorkoutName(short: "Fartlek")
    static let optional = TrainerWorkoutName(short: "Opcional", dayTitle: "Rodagem", inline: "rodagem opcional", form: .feminine)
    static let mediumLong = TrainerWorkoutName(short: "Média-longa", form: .feminine)
    static let hillRun = TrainerWorkoutName(short: TrainerEngineText.hillRunName, form: .feminine)
    static let easy = TrainerWorkoutName(short: "Rodagem", form: .feminine)
    static let race = TrainerWorkoutName(short: "Prova", form: .feminine, session: "prova")
    static let off = TrainerWorkoutName(short: TrainerEngineText.offTitle, form: .feminine, session: "folga")

    static let generic = [threshold, vo2max, long, optional, easy, race, off]

    static let titled = [
        threshold, referencePace, racePace, tempo, progressiveThreshold, goalPace, hills, shortReps, vo2max, long, fartlek, optional, mediumLong, hillRun, easy, race,
    ].sorted { $0.short.count > $1.short.count }
}
