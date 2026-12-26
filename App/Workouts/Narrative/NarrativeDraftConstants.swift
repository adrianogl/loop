enum NarrativeDraftConstants {
    static let sectionTitles: [NarrativeSectionKind: String] = [
        .summary: "Em resumo", .workout: "Como o treino evoluiu", .heartRate: "O que a FC mostra", .worked: "O que este treino trabalhou", .compared: "Comparado com os anteriores",
        .context: "No contexto dos seus treinos", .goal: "Na sua meta", .positive: "O que saiu bem", .next: "Para o próximo treino assim",
    ]
    static let kindsThatNeedData: [NarrativeSectionKind] = [.compared, .goal]
    static let oldSummaryKinds: [NarrativeSectionKind] = [.summary, .workout]
    static let longSeriesRepeats = 6
    static let thirds = 3
    static let start = "Começo"
    static let middle = "Meio"
    static let end = "Fim"
    static let pace = "Ritmo"
    static let heartRate = "FC"
    static let pauses = "Pausas"
    static let trots = "Trotes"
    static let rangeTitleFormat = "%@, %dº ao %dº: %@/km"
    static let paceTitleFormat = "Ritmo: %@/km"
    static let heartRateTitleFormat = "FC: %d bpm"
    static let period = "."
    static let thirdStep = 2.0
    static let minimumRegularRepeats = 3
    static let maxListedRests = 3
    static let betweenFormat = "Os %d %@ ficaram entre %@ e %@/km"
    static let sameFormat = "Os %d %@ saíram a %@/km"
    static let allOnTarget = ", todos no alvo"
    static let noneOnTarget = ", nenhum no alvo"
    static let someOnTargetFormat = ", com %d no alvo"
    static let slowest = "Foi o trecho mais lento da série."
    static let fastest = "Foi o trecho mais rápido da série."
    static let meanHeartRateFormat = "A FC média foi de %d bpm"
    static let sameHeartRate = ", igual à do trecho anterior"
    static let higherHeartRateFormat = ", %d a mais que no trecho anterior"
    static let lowerHeartRateFormat = ", %d a menos que no trecho anterior"
    static let oneByOneFormat = "Um a um, eles saíram a %@/km"
    static let eachFaster = "Cada um foi mais rápido que o anterior."
    static let eachSlower = "Cada um foi mais lento que o anterior."
    static let heartRateBetweenFormat = "Ela ficou entre %d e %d bpm."
    static let heartRateEndsFormat = "Ela foi de %d bpm no 1º %@ a %d no último."
    static let restOneFormat = "A pausa foi de %@."
    static let trotOneFormat = "O trote foi de %@."
    static let restSameFormat = "As %d pausas foram de %@."
    static let trotSameFormat = "Os %d trotes foram de %@."
    static let restRangeFormat = "Foram de %@ a %@, e o descanso mais longo veio depois do %dº %@."
    static let restOnePlannedFormat = "A pausa foi de %@, como previsto."
    static let trotOnePlannedFormat = "O trote foi de %@, como previsto."
    static let restPlannedFormat = "As %d foram de %@, como previsto."
    static let trotPlannedFormat = "Os %d foram de %@, como previsto."
    static let restExpectedFormat = "O previsto era %@ em cada descanso."
    static let restKeptOneFormat = "%d descanso saiu como previsto, em %@."
    static let restKeptFormat = "%d descansos saíram como previsto, em %@."
    static let restItemFormat = "o descanso depois do %dº %@ durou %@"
    static let restNextFormat = "O %@ seguinte saiu a %@/km, e o anterior, a %@/km."
    static let restTolerance = 5.0
    static let trotSpeed = 1.5
}
