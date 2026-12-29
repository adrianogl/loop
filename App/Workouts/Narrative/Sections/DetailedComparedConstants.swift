import Insights

struct DetailedComparedReading: Hashable {
    let pace: DetailedDirection
    let heartRate: DetailedDirection
}

enum DetailedComparedConstants {
    static let dateFormat = "%d de %@"
    static let comparisonFormat = "Em relação ao treino de %@, %@."
    static let moreRepeatsFormat = "você fez %d %@ a mais"
    static let fewerRepeatsFormat = "você fez %d %@ a menos"
    static let moreKilometersFormat = "você correu %@ km a mais"
    static let fewerKilometersFormat = "você correu %@ km a menos"
    static let morePartFormat = "%@ %@ teve %@ a mais"
    static let fewerPartFormat = "%@ %@ teve %@ a menos"
    static let volumeStepKilometers = 1.0
    static let latestFormat = "O treino parecido mais recente foi o de %@."
    static let equal = "Os dois treinos saíram iguais em ritmo e FC."
    static let moreVolume = "Você fez mais com ritmo e FC parecidos."
    static let lessVolume = "Você fez menos com ritmo e FC parecidos."
    static let samePace = "o ritmo foi o mesmo"
    static let fasterFormat = "o ritmo foi %@ mais rápido"
    static let slowerFormat = "o ritmo foi %@ mais lento"
    static let sameHeartRate = "a FC foi a mesma"
    static let lowerHeartRateFormat = "a FC ficou %d bpm mais baixa"
    static let higherHeartRateFormat = "a FC ficou %d bpm mais alta"
    static let meanings: [DetailedComparedReading: String] = [
        DetailedComparedReading(pace: .lower, heartRate: .lower): "Ritmo e FC melhoraram ao mesmo tempo, e isso pode indicar que o seu corpo está gastando menos para correr assim.",
        DetailedComparedReading(pace: .lower, heartRate: .same): "Você correu mais rápido sem a FC subir, e isso pode indicar evolução.",
        DetailedComparedReading(pace: .lower, heartRate: .higher): "O ritmo melhorou e a FC subiu junto, então parte da diferença pode ter vindo de mais esforço.",
        DetailedComparedReading(pace: .same, heartRate: .lower): "O ritmo mudou pouco, com a FC mais baixa. Isso pode indicar que o seu corpo está gastando menos para correr assim.",
        DetailedComparedReading(pace: .same, heartRate: .same): "São diferenças pequenas, então os dois treinos ficaram no mesmo nível.",
        DetailedComparedReading(pace: .same, heartRate: .higher): "O ritmo mudou pouco, mas custou mais batimentos. Um treino só não basta para dizer por quê.",
        DetailedComparedReading(pace: .higher, heartRate: .lower): "Você correu mais devagar e a FC acompanhou, então o esforço também foi menor.",
        DetailedComparedReading(pace: .higher, heartRate: .same): "O ritmo saiu mais lento com a FC parecida. Um treino só não mostra tendência.",
        DetailedComparedReading(pace: .higher, heartRate: .higher): "O ritmo saiu mais lento e a FC, mais alta. Um treino só não mostra tendência.",
    ]
    static let otherOneFormat = "O treino de %@ tem outro formato e fica só como referência."
    static let otherMany = "Os de outro formato ficam só como referência."
    static let onlyOtherOneFormat = "Nenhum treino dos últimos %d dias tem o mesmo formato. O da tabela fica só como referência."
    static let onlyOtherManyFormat = "Nenhum treino dos últimos %d dias tem o mesmo formato. Os da tabela ficam só como referência."
    static let otherSeries = "O ritmo e a FC mudam com o tamanho de cada tiro e com a pausa."
    static let otherDistance = "O ritmo e a FC mudam com a distância e com o tipo de esforço."
}
