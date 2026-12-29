enum DetailedNarrativeFallbackConstants {
    static let period = "."
    static let itemSeparator = ", "
    static let andSeparator = " e "
    static let secondsPerMinute = 60
    static let minimumClimb = 10.0
    static let minimumSplits = 4
    static let halfStep = 4
    static let minimumSlowKilometer = 10.0
    static let climbStep = 4.0
    static let maximumKilometerRange = 15.0
    static let minimumAdviceRepeats = 4
    static let highDriftPercent = 5.0

    static let readings: [DetailedPaceShape: String] = [
        .steady: "Você manteve o ritmo do começo ao fim %@.",
        .recovered: "Você terminou mais forte do que passou pelo meio %@.",
        .partlyRecovered: "O ritmo caiu no meio %@, e você recuperou só parte no fim.",
        .settled: "Você abriu mais rápido que o pedido e entrou no alvo ao longo %@.",
        .faded: "O ritmo caiu ao longo %@.",
        .built: "Você foi mais rápido no fim do que no começo %@.",
        .uneven: "O ritmo oscilou ao longo %@.",
    ]
    static let runningReadings: [DetailedPaceShape: String] = [
        .steady: "Você manteve o ritmo do começo ao fim.",
        .built: "Você terminou mais rápido do que começou.",
        .faded: "O ritmo caiu na segunda metade.",
        .uneven: "As duas metades saíram parecidas, com variação de um km para o outro.",
    ]
    static let fadeReadingFormat = "O ritmo caiu a partir do km %d."
    static let fadeDescentReadingFormat = "A partir do km %d você foi mais rápido, com a ajuda da descida."
    static let descentReading = "Você terminou mais rápido do que começou, com a ajuda da descida."
    static let highlightPace = (lower: "O que mais muda em relação aos treinos parecidos é o ritmo, %@ mais rápido que a média.", higher: "O que mais muda em relação aos treinos parecidos é o ritmo, %@ mais lento que a média.")
    static let highlightHeartRate = (lower: "O que mais chama a atenção é a FC, %@ bpm abaixo da média dos treinos parecidos.", higher: "O que mais chama a atenção é a FC, %@ bpm acima da média dos treinos parecidos.")
    static let highlightNone = "O ritmo e a FC ficaram perto da média dos seus treinos parecidos."
    static let readingManyFormat = "dos %@"
    static let readingOneFormat = "do %@"
    static let workFormat = "Foram %@ km no total, com %@ km %@ a %@/km"
    static let partManyFormat = "nos %@"
    static let partOneFormat = "no %@"
    static let workHeartRateFormat = " e FC média de %d bpm"
    static let hitAllFormat = "Os %d %@ ficaram no alvo%@."
    static let hitFormat = "%d dos %d %@ %@ no alvo%@."
    static let hitNoneFormat = "Nenhum dos %d %@ ficou no alvo."
    static let hitTolerance = " ou um pouco acima dele"
    static let stayedOne = "ficou"
    static let stayedMany = "ficaram"

    static let easyFormat = "Você rodou %@ a %@/km"
    static let easyHeartRateFormat = ", com FC média de %d bpm"
    static let easyStridesFormat = "As acelerações de %@ no fim soltaram a passada para a parte forte."
    static let onlyStridesFormat = "Você fez %@ de acelerações para soltar a passada."

    static let singleFormat = "Você fez %@ a %@/km"
    static let lapSameFormat = "Todas as voltas%@ saíram a %@/km."
    static let lapSteadyFormat = "As voltas%@ ficaram entre %@ e %@/km, sem perda de ritmo."
    static let lapRecoveredFormat = "O ritmo caiu no meio, até %@/km, e voltou: a última volta%@ saiu a %@/km."
    static let lapPartlyRecoveredFormat = "O ritmo caiu no meio, até %@/km, e voltou só em parte: a última volta%@ saiu a %@/km."
    static let lapFadedFormat = "Você abriu a %@/km e perdeu ritmo: a última volta%@ saiu a %@/km."
    static let lapBuiltFormat = "Você abriu a %@/km e ganhou ritmo: a última volta%@ saiu a %@/km."
    static let lapInsideFormat = "As voltas%@ foram de %@ a %@/km, todas dentro do alvo."
    static let lapNeutralFormat = "Você abriu a %@/km, e a última volta%@ saiu a %@/km, sempre no ritmo pedido ou mais rápido."
    static let lapClimbFormat = "Você abriu a %@/km, e a última volta%@ saiu a %@/km. A subida pesou nessa diferença."
    static let lapReliefFormat = "Você abriu a %@/km, e a última volta%@ saiu a %@/km. O relevo pesou nessa diferença."
    static let fullLapOne = " cheia"
    static let fullLapMany = " cheias"
    static let lapUnevenFormat = "As voltas%@ oscilaram entre %@ e %@/km."

    static let placeSuffixes: [DetailedTargetPlace: String] = [
        .inside: ", dentro do alvo", .slightlyFaster: ", um pouco acima do alvo", .faster: ", mais rápido que o alvo", .slower: ", mais lento que o alvo",
        .heartRateAbove: ", com FC acima do alvo", .heartRateBelow: ", com FC abaixo do alvo", .unfinished: ", sem completar a distância",
    ]
    static let placesOne: [DetailedTargetPlace: String] = [
        .inside: "dentro do alvo", .slightlyFaster: "um pouco acima do alvo", .faster: "mais rápido que o alvo", .slower: "mais lento que o alvo",
        .heartRateAbove: "com FC acima do alvo", .heartRateBelow: "com FC abaixo do alvo", .unfinished: "sem completar a distância",
    ]
    static let placesMany: [DetailedTargetPlace: String] = [.faster: "mais rápidos que o alvo", .slower: "mais lentos que o alvo"]
    static let placeAllFormat = "Todos os %d %@ ficaram %@."
    static let placeMixedFormat = "Dos %d %@, %@."
    static let placeFirstFormat = "%d %@ %@"
    static let leftOne = "saiu"
    static let leftMany = "saíram"
    static let shortPlacesOne: [DetailedTargetPlace: String] = [.slightlyFaster: "um pouco acima", .faster: "mais rápido", .slower: "mais lento"]
    static let shortPlacesMany: [DetailedTargetPlace: String] = [.faster: "mais rápidos", .slower: "mais lentos"]

    static let finishedOne = " completo"
    static let finishedManyFormat = "%@ completos"
    static let abandonedFormat = "Você não completou o último %@%@."
    static let abandonedOneFormat = "Você não completou o %@%@."
    static let abandonedSizeFormat = " de %@"
    static let seriesAverageFormat = "A média foi de %@/km."
    static let openedLaterFormat = "O %dº saiu a %@/km%@."
    static let openedFormat = "Você abriu a %@/km%@."
    static let seriesSteadyFormat = "Os %d %@ saíram quase iguais, entre %@ e %@/km%@."
    static let seriesSameFormat = "Os %d %@ saíram a %@/km%@."
    static let seriesSteadyPlaceFormat = ", todos %@"
    static let seriesSettledFormat = "Depois o ritmo entrou no alvo, e o último%@ saiu a %@/km."
    static let seriesRecoveredFormat = "O ritmo caiu até o %dº, a %@/km, e depois voltou: o último%@ saiu a %@/km."
    static let seriesPartlyRecoveredFormat = "O ritmo caiu até o %dº, a %@/km, e depois voltou só em parte: o último%@ saiu a %@/km."
    static let seriesFadedFormat = "O ritmo caiu, e o último%@ saiu a %@/km, o mais lento."
    static let seriesFadedEarlierFormat = "O ritmo caiu: o %dº foi o mais lento, a %@/km, e o último%@ saiu a %@/km."
    static let seriesBuiltFormat = "Depois ganhou ritmo, e o último%@ saiu a %@/km, o mais rápido."
    static let seriesBuiltEarlierFormat = "Depois ganhou ritmo: o %dº foi o mais rápido, a %@/km, e o último%@ saiu a %@/km."
    static let seriesUnevenFormat = "O ritmo oscilou: o mais rápido foi o %dº, a %@/km, e o mais lento, o %dº, a %@/km."

    static let runningFormat = "Você correu %@ km a %@/km"
    static let runningBeforeFormat = "Você correu %@ km a %@/km antes %@"
    static let halvesSteadyFormat = "Você manteve o ritmo: %@/km na primeira metade e %@/km na segunda."
    static let halvesFasterFormat = "Você terminou mais rápido do que começou: %@/km na primeira metade e %@/km na segunda."
    static let descentHelped = "A descida ajudou nessa diferença."
    static let halvesSlowerFormat = "O ritmo caiu na segunda metade: de %@/km para %@/km."
    static let halvesClimbFormat = "A segunda metade saiu a %@/km, contra %@/km na primeira, e a subida explica a maior parte da diferença."
    static let halvesEqualFormat = "As duas metades saíram quase iguais, a %@/km e %@/km."
    static let halvesVariedFormat = "As duas metades saíram quase iguais, a %@/km e %@/km, mas o ritmo variou entre os km, de %@ a %@/km."
    static let slowestClimbFormat = "O km %d, com %d m de subida, foi o mais lento, a %@/km."
    static let slowestFormat = "O km %d foi o mais lento, a %@/km."
    static let rangeFormat = "Os km ficaram entre %@ e %@/km."
}
