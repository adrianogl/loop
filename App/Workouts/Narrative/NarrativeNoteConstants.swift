import Insights

enum NarrativeNoteConstants {
    static let completionFormat = "Você fez %@ km dos %@ km planejados, %d%% da distância."
    static let completionAverageFormat = "Nos treinos parecidos, a média foi de %d%%."
    static let fadeFormat = "O ritmo caiu a partir do km %d: até ali a média era de %@/km, e dali até o fim foi de %@/km."
    static let fadeDescentFormat = "Até o km %d a média era de %@/km, e dali até o fim foi de %@/km, com a ajuda da descida."
    static let slowdownDescentFormat = "Descontado o desnível, o ritmo caiu: o km %d saiu %@ mais lento que o de antes."
    static let slowdownFormat = "O km %d saiu %@ mais lento que o ritmo de antes."
    static let slowdownLevelFormat = "O km %d saiu %@ mais lento que o ritmo de antes, já descontado o desnível."
    static let similarFadeFormat = "Nos treinos parecidos, a queda costuma vir no km %d."
    static let othersFormat = "%@ %d %@ %@, "
    static let fellFormat = "o ritmo caiu antes do fim em %d %@."
    static let fellNone = "o ritmo não caiu antes do fim em nenhum."
    static let fellNoneFeminine = "o ritmo não caiu antes do fim em nenhuma."
    static let fellOnlyFormat = "%@ %@ %@, o ritmo caiu antes do fim."
    static let heldOnlyFormat = "%@ %@ %@, o ritmo não caiu antes do fim."
    static let heldOnlyTooFormat = "%@ %@ %@, o ritmo também não caiu antes do fim."
    static let continuousFormat = "Você correu os %@ km sem parar."
    static let driftNone = "Para o mesmo ritmo, ela não subiu da primeira para a segunda metade, então o fim custou o mesmo que o começo."
    static let driftFormat = "Para o mesmo ritmo, ela subiu %d%% da primeira para a segunda metade."
    static let driftNormalPercent = 5
    static let driftNormalLong = "Até 5% é o normal num treino longo."
    static let driftAboveLong = "Até 5% é o normal num treino longo, então o fim custou mais que o esperado."
    static let driftNormal = "Até 5% é normal."
    static let driftAbove = "Até 5% é normal, então o fim custou mais que o esperado."
    static let driftAverageFormat = "Nos treinos parecidos, a média foi de %d%%."
    static let trendFormat = "No ritmo de %@/km, a sua FC foi de %d para %d bpm em %d dias de treinos parecidos."
    static let trendSameFormat = "No ritmo de %@/km, a sua FC ficou em %d bpm em %d dias de treinos parecidos."
    static let trendMeanings: [DetailedTone: String] = [
        .good: "Correr no mesmo ritmo com menos batimentos pode indicar que o seu corpo está gastando menos.",
        .fix: "O mesmo ritmo está custando mais batimentos, e os números não dizem por quê.",
        .info: "É uma variação pequena, sem tendência clara.",
    ]
    static let startWeighed = "O começo rápido pode ter pesado na segunda metade."
    static let readinessDayFormat = "A sua prontidão no dia era %d."
    static let readinessFormat = "Nos treinos parecidos, você completou em média %@ da distância com prontidão %@ e %@ com %@."
    static let weekFormat = "Você chegou com a semana %@: %@ km nos %d dias antes, contra %@ km por semana nas %d semanas anteriores%@."
    static let weekAboveFormat = ", %d%% a mais"
    static let weekBelowFormat = ", %d%% a menos"
    static let weekIntervals = "Nesses dias também teve treino de tiros."
    static let weekLevels: [DetailedWeekLevel: String] = [
        .heavy: "pesada", .warm: "mais carregada", .slightlyWarm: "um pouco mais carregada", .even: "na média", .slightlyCool: "um pouco mais leve", .cool: "mais leve",
    ]
    static let weekMeanings: [DetailedWeekLevel: String] = [
        .heavy: "Tanto km a mais pode ter deixado as pernas mais cansadas para este treino.",
        .warm: "Esses km a mais podem ter pesado um pouco neste treino.",
        .slightlyWarm: "É uma diferença pequena, que sozinha não explica o resultado.",
        .even: "Em km, você não chegou nem mais carregado nem mais leve que o normal.",
        .slightlyCool: "É uma diferença pequena, que sozinha não explica o resultado.",
        .cool: "Chegar com menos km nas pernas pode ter ajudado neste treino.",
    ]
    static let explanations = Set([driftNormal, driftAbove, driftNormalLong, driftAboveLong, startWeighed, weekIntervals] + trendMeanings.values + weekMeanings.values)
    static let findingTopics: [DetailedFindingKind: [String]] = [
        .completion: ["planejad", "plano", "complet"], .fadeKm: ["pace", "ritmo", "/km", "queda", "caiu"], .hrDrift: ["FC"], .startPace: ["primeiro", "começ", "abriu"],
        .readiness: ["prontidão"], .weekLoad: ["semana", "dias"], .hrAtPace: ["FC"], .pauses: ["paus", "parad", "parou", "parar", "contínuo"], .repsConsistency: ["tiro", "vari", "recupera"],
        .goal: ["meta"],
    ]
    static let recommendationTopics: [DetailedRecommendationKind: [String]] = [
        .startPace: ["primeiro", "começ", "abr", "saíram"], .fuel: ["gel", "carbo", "pace", "ritmo", "queda", "caiu"], .swapDay: ["prontidão"], .easeWeek: ["semana", "dias"],
    ]
    nonisolated(unsafe) static let value = /km \d+(?:–\d+)?|\d{2}\/\d{2}|\d{1,2}:\d{2}(?:\/km)?|\d+(?:,\d+)?(?: ?(?:%|km|bpm|s\/km))?/
    nonisolated(unsafe) static let sentenceEnd = /[.!?](?=\s)/
    static let paceUnit = "/km"
    nonisolated(unsafe) static let wholeDecimal = /,0(?!\d)/
}
