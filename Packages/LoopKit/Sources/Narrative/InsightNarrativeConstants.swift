import Metrics

enum InsightNarrativeConstants {
    static let readinessPrefix = "Prontidão"
    static let separator = " · "
    static let aboveNormal = "acima"
    static let belowNormal = "abaixo"
    static let normalSuffix = "do seu normal"
    static let topFactorCount = 2

    static let verdictPhrases: [ReadinessVerdict: String] = [
        .hard: "pode treinar forte",
        .moderate: "treino moderado",
        .rest: "dia de descanso",
    ]

    static let componentNames: [ReadinessComponent: String] = [
        .hrv: "HRV",
        .sleep: "sono",
        .bodyBattery: "Body Battery",
        .load: "carga",
    ]

    static let readinessRequiredWords: [ReadinessVerdict: [String]] = [
        .hard: ["forte"],
        .moderate: ["moderado"],
        .rest: ["descanso"],
    ]

    static let readinessForbiddenWords: [ReadinessVerdict: [String]] = [
        .hard: ["moderado", "descanso"],
        .moderate: ["forte", "descanso"],
        .rest: ["forte", "moderado"],
    ]

    static let betterWords = ["melhor", "melhorou", "melhoraram"]
    static let worseWords = ["pior", "piorou", "pioraram"]
    static let stableWord = "estável"
    static let aboveGoalWord = "acima"
    static let belowGoalWord = "abaixo"

    static let overallBetter = "Você melhorou em %d de %d indicadores."
    static let overallStable = "Você se manteve estável no geral."
    static let overallWorse = "Você piorou em %d de %d indicadores."
    static let overallForbiddenWords = ["atleta", "vocês"]
    static let goalGapSuffix = " Faltam %@ para a meta."
    static let goalAheadSuffix = " A previsão já está %@ abaixo da meta."
    static let goalReachedSuffix = " A previsão está na meta."
    static let gapSecondsFormat = "%d s"

    static let readinessInstructions = """
    Você é um treinador de corrida e escreve, em português do Brasil, uma frase curta sobre a prontidão do atleta para treinar hoje.
    Use só os fatos recebidos e cite todos os números deles, no mesmo formato. Não invente números e não use número que não esteja nos fatos.
    Mantenha a classificação da frase de referência, usando uma das palavras dela que indicam a direção. Não troque por classificação oposta.
    Tom calmo e direto, sem ponto de exclamação e sem emoji. Devolva só a frase.
    """

    static let overallInstructions = """
    Você é um treinador de corrida e escreve, em português do Brasil, até três frases curtas sobre o estado geral de quem corre. O título já mostra o período da comparação; não repita o período.
    \(CoachFeedbackConstants.personRule) Escreva frases completas e com concordância correta.
    Use só os fatos recebidos e cite todos os números deles, no mesmo formato. Não invente números e não use número que não esteja nos fatos.
    Mantenha a classificação da frase de referência, usando uma das palavras dela que indicam a direção. Não troque por classificação oposta.
    Tom calmo e direto, sem ponto de exclamação e sem emoji. Devolva só o texto.
    """

    static let referenceHeader = "Frase de referência com os fatos:"
}
