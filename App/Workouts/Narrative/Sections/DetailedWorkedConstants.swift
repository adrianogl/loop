import WorkoutAnalysis

enum DetailedWorkedConstants {
    static let names: [RunKind: String] = [.easy: "uma rodagem", .long: "um longão", .tempo: "um treino de limiar", .intervals: "um treino de tiros"]
    static let anyName = "um treino assim"
    static let purposeFormat = "O objetivo de %@ é %@"
    static let workFormat = "Para isso conta o tempo em ritmo forte: foram %@ somados %@."
    static let singleFormat = "Para isso conta o tempo em ritmo forte: foram %@ %@."
    static let aloneFormat = "Foram %@ em ritmo forte."
    static let wholeZonesFormat = "No treino inteiro, foram %@ em Z4–Z5."
    static let wholeNoZones = "No treino inteiro, você não passou por Z4–Z5."
    static let runningFormat = "Você correu por %@"
    static let zonesFormat = ", com %@ em Z4–Z5"
    static let noZones = ", sem passar por Z4–Z5"
    static let period = "."
    static let effectFormat = "O relógio marcou %@ de efeito aeróbico"
    static let effectLevelFormat = ": %@."
    static let effectRanges = [
        "manutenção": ", na faixa de manutenção.", "melhora": ", na faixa de melhora.", "grande melhora": ", na faixa de grande melhora.", "excessivo": ", na faixa de esforço excessivo.",
    ]
}
