enum DetailedHeartRateConstants {
    static let step = 5
    static let minimumSplits = 6
    static let shortRepeatMeters = 600.0
    static let singleFormat = "No %@, a FC média foi de %d bpm."
    static let thirdsFormat = "A FC média foi de %d bpm no começo da série, %d no meio e %d no fim."
    static let endsFormat = "A FC média foi de %d bpm no primeiro %@ e de %d no último."
    static let flat = "Ela quase não mudou, então o esforço ficou parecido do começo ao fim."
    static let sameEffort = "O esforço ficou parecido do começo ao fim."
    static let higherFormat = "São %d bpm a mais no fim. É comum a FC subir ao longo de uma série."
    static let higherSame = "São %d bpm a mais no fim, no mesmo ritmo, então os últimos custaram mais. É comum a FC subir ao longo de uma série."
    static let higherSlower = "São %d bpm a mais no fim, mesmo com o ritmo mais lento, então os últimos custaram mais. É comum a FC subir ao longo de uma série."
    static let higherFaster = "Você também acelerou no fim, e isso pode explicar a subida."
    static let lowerFormat = "São %d bpm a menos no fim."
    static let lowerSame = "São %d bpm a menos no fim, no mesmo ritmo. Isso pode indicar que você recuperou bem nas pausas."
    static let lowerFaster = "São %d bpm a menos no fim, mesmo com o ritmo mais rápido. Isso pode indicar que você recuperou bem nas pausas."
    static let lowerSlower = "O ritmo também ficou mais lento, e isso pode explicar a queda."
    static let sizedFormat = "No %@ de %@, a FC média foi de %d bpm."
    static let thirdsSameFormat = "A FC média foi a mesma no começo, no meio e no fim da série, %d bpm."
    static let endsSameFormat = "A FC média foi a mesma no primeiro e no último %@, %d bpm."
    static let recoveryOneFormat = "Na pausa, ela caiu %d bpm antes de você sair de novo."
    static let recoveryFormat = "Nas pausas, ela caiu %d bpm em média antes de você sair de novo."
    static let shortRepeats = "Em tiro curto a FC demora a subir, por isso o ritmo diz mais sobre o esforço que ela."
    static let meanFormat = "A FC média foi de %d bpm."
    static let runningSameFormat = "Ela ficou igual nos %d primeiros e nos %d últimos km, em %d bpm."
    static let runningEndsFormat = "Ela foi de %d bpm nos %d primeiros km para %d nos %d últimos."
}
