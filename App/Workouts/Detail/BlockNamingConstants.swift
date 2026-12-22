enum BlockNamingConstants {
    static let ordinals = [
        "primeiro", "segundo", "terceiro", "quarto", "quinto", "sexto", "sétimo", "oitavo", "nono", "décimo",
        "décimo primeiro", "décimo segundo", "décimo terceiro", "décimo quarto", "décimo quinto",
        "décimo sexto", "décimo sétimo", "décimo oitavo", "décimo nono", "vigésimo",
    ]
    static let repeatNoun = "tiro"
    static let repeatPlural = "tiros"
    static let blockNoun = "bloco"
    static let blockPlural = "blocos"
    static let recoverySingular = "recuperação"
    static let recoveryPlural = "recuperações"
    static let warmup = "aquecimento"
    static let strides = "strides"
    static let cooldown = "desaquecimento"
    static let after = "depois do"
    static let from = "do"
    static let to = "ao"
    static let and = "e"
    static let of = "de"
    static let sectionWarmup = "Aquecimento"
    static let sectionCooldown = "Desaquecimento"
    static let sectionMain = "Parte principal"
    static let sectionSeriesFormat = "Série · %d × %@"
    static let tableRepeatFormat = "%dº tiro"
    static let tableBlockFormat = "%dº bloco"
    static let tableRecovery = "Trote"
    static let tableWarmup = "Aquec."
    static let tableCooldown = "Desaquec."
    static let rowWarmup = "Aquece"
    static let rowCooldown = "Desaquece"
    static let rowOrdinalFormat = "%dº"
    static let rowSeparator = ", "
    static let sectionStridesAtEnd = "Strides no fim"
    static let workoutNouns: [(keyword: String, noun: String, feminine: Bool)] = [
        ("rodagem", "rodagem", true),
        ("longao", "longão", false),
        ("regenerativ", "regenerativo", false),
        ("prova", "prova", true),
    ]
    static let targetFormat = "alvo %@"
    static let lastPartialFormat = "Últimos %d m"
    static let partialRounding = 10.0
    static let minuteUnit = "min"
    static let secondUnit = "s"
}
