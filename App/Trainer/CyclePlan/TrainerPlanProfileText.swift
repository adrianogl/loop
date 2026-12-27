import Foundation
import Insights

enum TrainerPlanProfileText {
    static let section = "Como este plano vai ser"

    private typealias C = TrainerPlanProfileCardConstants
    private typealias P = TrainerCyclePlanText

    private static let amounts = ["baixo", "moderado", "alto", "muito alto"]
    private static let intensities = ["baixa", "moderada", "alta"]
    private static let longs = ["curto", "médio", "longo", "muito longo"]

    static func name(_ character: TrainerPlanCharacter) -> String {
        switch character {
        case .light: "Plano leve"
        case .balanced: "Plano equilibrado"
        case .volume: "Plano de muito volume"
        case .intensity: "Plano de muita intensidade"
        case .heavy: "Plano pesado"
        }
    }

    static func description(_ character: TrainerPlanCharacter) -> String {
        switch character {
        case .light: "Pouco volume e pouco treino forte. Serve para voltar ou recuperar."
        case .balanced: "Volume e treino forte dentro do que você já faz."
        case .volume: "O cansaço vem dos km, não da velocidade. As rodagens precisam ser leves de verdade."
        case .intensity: "O cansaço vem dos treinos fortes. Os km ficam abaixo do que você já correu."
        case .heavy: "Muito volume e treino forte ao mesmo tempo. Cuide do sono e respeite as semanas leves."
        }
    }

    static func rows(_ profile: TrainerPlanProfile, focus: TrainerFocus?) -> [TrainerPlanProfileRow] {
        [
            TrainerPlanProfileRow(
                title: "Volume", level: profile.volumeLevel, levels: C.levels, word: word(amounts, profile.volumeLevel),
                detail: "pico de \(P.wholeKilometers(profile.peakMeters)); sua maior semana até hoje teve \(P.wholeKilometers(profile.largestWeekMeters))"
            ),
            TrainerPlanProfileRow(
                title: "Intensidade", level: profile.intensityLevel, levels: C.intensityLevels, word: word(intensities, profile.intensityLevel),
                detail: intensity(profile, focus: focus)
            ),
            TrainerPlanProfileRow(
                title: "Longão", level: profile.longLevel, levels: C.levels, word: word(longs, profile.longLevel),
                detail: "até \(P.wholeKilometers(profile.longMeters)), cerca de \(duration(profile.longSeconds))"
            ),
            TrainerPlanProfileRow(
                title: "Aumento", level: profile.increaseLevel, levels: C.levels, word: word(amounts, profile.increaseLevel), detail: increase(profile)
            ),
        ]
    }

    private static func word(_ words: [String], _ level: Int) -> String { words[min(max(level, 1), words.count) - 1] }

    private static func intensity(_ profile: TrainerPlanProfile, focus: TrainerFocus?) -> String {
        if profile.qualityWeeks == 0 { return "sem treino forte" }
        if focus == .comeback { return "treino forte só na segunda metade" }
        if profile.qualityWeeks < profile.weeks { return "treino forte em parte das semanas" }
        let count = Int(profile.qualityPerWeek.rounded())
        if abs(profile.qualityPerWeek - Double(count)) > C.strongTolerance { return "\(Int(profile.qualityPerWeek)) ou \(Int(profile.qualityPerWeek) + 1) treinos fortes por semana" }
        return count == 1 ? "1 treino forte por semana" : "\(count) treinos fortes por semana"
    }

    private static func increase(_ profile: TrainerPlanProfile) -> String {
        let percent = Int((profile.increaseShare * 100).rounded())
        let average = P.wholeKilometers(profile.averageMeters)
        return percent > 0 ? "\(percent)% acima da sua média recente, de \(average)" : "dentro da sua média recente, de \(average)"
    }

    private static func duration(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60 / C.minuteStep).rounded() * C.minuteStep)
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60)h" + String(format: "%02d", minutes % 60)
    }
}
