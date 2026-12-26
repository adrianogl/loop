enum DetailedEvolutionConstants {
    static let meanings: [DetailedPaceShape: String] = [
        .steady: "Manter o mesmo ritmo do primeiro ao último mostra que a saída foi na medida para o treino.",
        .recovered: "Você perdeu ritmo no meio e recuperou, sinal de que ainda tinha reserva.",
        .partlyRecovered: "Você recuperou só parte do que perdeu, e isso mostra onde o treino pesou.",
        .settled: "O começo saiu mais forte que o pedido, e dali em diante você controlou o ritmo.",
        .faded: "Quando o ritmo cai aos poucos até o fim, o começo pode ter saído forte demais para o treino inteiro.",
        .built: "Ganhar ritmo até o fim mostra que você guardou força para terminar.",
        .uneven: "Como as mudanças não seguiram uma direção, não dá para dizer que o treino pesou mais no fim.",
    ]
    static let steadySingle = "Manter o mesmo ritmo do começo ao fim mostra que a saída foi na medida para o treino."
    static let runningMeanings: [DetailedPaceShape: String] = [
        .steady: "Segurar o mesmo ritmo até o fim mostra que a saída foi na medida para a distância.",
        .faded: "Quando o ritmo cai antes do fim, o começo pode ter sido forte demais para a distância.",
        .built: "Terminar mais rápido mostra que você guardou força para o fim.",
    ]
    static let endsFormat = "Os %d primeiros %@ saíram a %@/km em média, e os %d últimos, a %@/km."
    static let sameEndsFormat = "Os %d últimos %@ saíram na mesma média dos %d primeiros, %@/km."
    static let othersFormat = "O treino também teve %@."
    static let otherFormat = "%@ a %@/km"
    static let otherOnTarget = " (no alvo)"
    static let othersOnTarget = " (todos no alvo)"
    static let otherOffTarget = " (fora do alvo)"
    static let otherHitsFormat = " (%d no alvo)"
}
