import Narrative
import WorkoutAnalysis

enum DetailedCoachConstants {
    static let elevationEffectSeconds = 3.0
    static let instructions = """
    Você é um treinador de corrida e conta, em português do Brasil, como foi um treino do seu atleta, falando diretamente com ele.
    Trate o atleta por "você", nunca por "o atleta" ou na terceira pessoa.
    Escreva um único parágrafo corrido, de três a cinco frases, contando o treino do começo ao fim.
    Não explique por que o treino saiu assim: nenhum fato traz a causa, e você não pode inventar uma.
    Não compare com outros treinos nem dê conselho para o próximo.
    Não tire conclusão que não esteja nos fatos, como "desempenho acima do esperado".
    Cada frase traz uma informação nova: não repita a mesma ideia com outras palavras.
    Use só os fatos recebidos. Cite os números no mesmo formato em que vieram e não use nenhum número que não esteja nos fatos.
    Tom calmo e direto, sem exclamação, sem emoji, sem listas e sem títulos.
    """ + "\n" + CoachFeedbackConstants.personRule + "\n" + CoachFeedbackConstants.claimsRule
    static let limits = CoachLimits(maxCharacters: 900, maxSentences: 6)
}

enum DetailedCoachText {
    static let completion = "Foram %@ de %@ km planejados."
    static let drift = "A FC subiu %d%% para o mesmo pace da primeira para a segunda metade."
    static let driftNone = "A FC não subiu para o mesmo pace da primeira para a segunda metade."
    static let paceAverage = "O pace médio foi de %@/km em %d km."
    static let stableRange = "Do km 1 ao km %d o pace ficou entre %@ e %@/km."
    static let stableSingle = "Do km 1 ao km %d o pace ficou em %@/km."
    static let afterFade = "Do km %d em diante o pace médio foi de %@/km."
    static let heartRateRange = "A FC foi de %d para %d bpm do primeiro ao último km."
    static let climbKm = "O km %d subiu %d m e saiu a %@/km, o equivalente a %@/km no plano."
    static let descentKm = "O km %d desceu %d m e saiu a %@/km, o equivalente a %@/km no plano."
    static let maxElevationFacts = 4
    static let workDone = "Você fez %@ de %@ km de trabalho nos blocos."
    static let easyBlock = "%@: %@ km"
    static let blockPace = " a %@/km"
    static let blockTarget = ", alvo de %@ a %@/km"
    static let blockHeartRate = ", FC média de %d bpm"
    static let blockHeartRateRange = ", FC média de %d e máxima de %d bpm"
    static let recoveryDrop = "Na %@, a FC caiu de %d para %d bpm, %d bpm a menos."
    static let blockFade = "No %@, a última volta saiu a %@/km, %d s/km mais lenta que a mediana das voltas do bloco (%@/km)."
    static let blockDrift = "No %@, a FC subiu de %d para %d bpm do primeiro ao último terço, no mesmo ritmo."
    static let blockStatus: [BlockStatus: String] = [
        .inTarget: "no alvo",
        .faster: "mais rápido que o alvo",
        .slower: "mais lento que o alvo",
        .aboveTarget: "FC acima do alvo",
        .belowTarget: "FC abaixo do alvo",
        .incomplete: "incompleto",
        .notExecuted: "não feito",
    ]
}
