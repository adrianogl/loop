import WorkoutAnalysis

enum DetailedComparisonConstants {
    static let outlierShare = 0.10
    static let outlierMinimumRuns = 3
    static let paceStep = 5.0
    static let heartRateStep = 3.0
    static let distanceStep = 0.1
    static let recordMinimumRuns = 3
    static let nouns: [RunKind: DetailedKindNoun] = [
        .easy: DetailedKindNoun(singular: "rodagem", plural: "rodagens", isFeminine: true),
        .long: DetailedKindNoun(singular: "longão", plural: "longões", isFeminine: false),
        .tempo: DetailedKindNoun(singular: "limiar", plural: "limiares", isFeminine: false),
        .intervals: DetailedKindNoun(singular: "treino de tiros", plural: "treinos de tiros", isFeminine: false),
        .race: DetailedKindNoun(singular: "prova", plural: "provas", isFeminine: true),
    ]
}

public struct DetailedKindNoun: Sendable, Equatable {
    public let singular: String
    public let plural: String
    public let isFeminine: Bool

    public static func of(_ kind: RunKind) -> DetailedKindNoun {
        DetailedComparisonConstants.nouns[kind] ?? DetailedKindNoun(singular: "treino", plural: "treinos", isFeminine: false)
    }

    public func form(_ masculine: String, _ feminine: String) -> String { isFeminine ? feminine : masculine }
}

enum DetailedComparisonText {
    static let shortPlan = "Ficou abaixo do plano."
    static let shortPlanDetail = "%@ de %@ km planejados."
    static let first = "%@ %@ em %d dias."
    static let otherFormat = "Nenhum %@ de formato parecido em %d dias."
    static let otherFormatFeminine = "Nenhuma %@ de formato parecido em %d dias."
    static let fastest = "%@ %@ mais %@."
    static let lowestHeartRate = "Sua FC mais baixa n%@ %@."
    static let faster = "Mais %@ que %@ %@."
    static let lowerHeartRate = "FC mais baixa que n%@ %@ %@."
    static let higherHeartRate = "FC mais alta que n%@ %@ %@."
    static let pattern = "No seu padrão de %@."
    static let paceDetail = "%@/km, contra %@ de média."
    static let blockPaceDetail = "%@/km nos blocos, contra %@ de média."
    static let heartRateDetail = "%d bpm, contra %d de média."
    static let blockHeartRateDetail = "%d bpm nos blocos, contra %d de média."
    static let paceAlone = "%@/km em %@ km."
    static let blockPaceAlone = "%@/km nos blocos."
}
