import CoreGraphics
import Insights

enum SameEffortViewConstants {
    static let title = "Ritmo na mesma FC"
    static let names: [SameEffortKind: String] = [.easy: "Rodagem", .threshold: "Limiar"]
    static let places: [SameEffortKind: String] = [.easy: "na rodagem", .threshold: "no limiar"]
    static let plurals: [SameEffortKind: String] = [.easy: "rodagens", .threshold: "treinos de limiar"]
    static let sources: [SameEffortKind: MetricKind] = [.easy: .zone2Pace, .threshold: .thresholdPace]
    static let pageTitles: [SameEffortKind: String] = [.easy: "Rodagem na mesma FC", .threshold: "Limiar na mesma FC"]

    static let heartRateFormat = "com FC %d"
    static let arrow = "→"
    static let changeFormat = "%@ s/km %@"
    static let unclear = "sem mudança clara"
    static let averageFormat = "Média de %d %@, no começo e agora."
    static let noiseFormat = "%@ s cabem na variação de um treino para outro."
    static let sameValue = "O ritmo é o mesmo do começo do período."
    static let missingFormat = "Faltam %d %@ para comparar."
    static let missingOne: [SameEffortKind: String] = [.easy: "Falta 1 rodagem para comparar.", .threshold: "Falta 1 treino de limiar para comparar."]
    static let unmeasured = "Os ritmos dos seus treinos são parecidos demais para medir como a FC muda com eles."

    static let fasterFormat = "Mais rápido %@ que %@."
    static let slowerFormat = "Mais lento %@ que %@."
    static let bothFormat = "%@ e %@"
    static let sameHeartRate = "Com a mesma FC."
    static let unclearHeadlineFormat = "Sem mudança clara %@."
    static let unclearSentenceFormat = "%@, a diferença na mesma FC cabe na variação de um treino para outro."
    static let othersUnclearFormat = "%@, ainda sem mudança clara."
    static let othersSlowerFormat = "%@, mais lento."
    static let othersMissingFormat = "%@, ainda faltam treinos para comparar."

    static let fadeTitle = "Fôlego no longão"
    static let fadeUnit = "de perda até o km 15"
    static let noFade = "Sem perda"
    static let noFadeUnit = "até o km 15"
    static let holds = "você segura bem"
    static let fades = "o fôlego cai no fim"
    static let holdsSymbol = "✓"
    static let fadeSummaryFormat = "Quanto a FC sobe, no mesmo ritmo, do km 3–8 para o km 10–15. Valor do meio dos %d últimos longões; até %d%% é bom."
    static let fadeMissingFormat = "Faltam %d longões de 15 km ou mais para medir."
    static let fadeMissingOne = "Falta 1 longão de 15 km ou mais para medir."
    static let limitFormat = "limite %d%%"
    static let percentFormat = "%d%%"

    static let detailHeartRateFormat = "Com FC %d, a sua média nas últimas %d %@."
    static let detailHeartRateMasculineFormat = "Com FC %d, a sua média nos últimos %d %@."
    static let fasterUp = "↑ mais rápido"
    static let fadeUp = "↑ perde mais"
    static let legendFormat = "Ponto: cada treino. Linha: média dos últimos %d."
    static let fadeLegend = "Ponto: cada longão. Em azul, os que contam agora."
    static let tableTitleFormat: [SameEffortKind: String] = [.easy: "As %d rodagens de agora", .threshold: "Os %d treinos de limiar de agora"]
    static let fadeTableTitleFormat = "Os %d longões de agora"
    static let day = "dia"
    static let pace = "ritmo"
    static let heartRate = "FC"
    static let fadeStart = "km 3–8"
    static let fadeEnd = "km 10–15"
    static let loss = "perda"
    static let paceAndHeartRateFormat = "%@ · %d"
    static let fadeTableNote = "Ritmo · FC média de cada trecho. A perda compara os dois no mesmo ritmo."

    static let decisionTitle = "Como o loop decide"
    static let decisionFormat = "O loop mede nos seus treinos quanto a FC sobe quando você acelera, e com isso leva todos para a mesma FC. No mesmo ritmo, ela varia uns 3%% de um dia para outro por calor, sono ou cansaço. Por isso a comparação é entre médias: %@ do período. Só conta como mudança o que passa de 1%% da FC, com pelo menos 90%% de chance."
    static let decisionGroups: [SameEffortKind: String] = [
        .easy: "as %d primeiras rodagens e as %d últimas", .threshold: "os %d primeiros treinos de limiar e os %d últimos",
    ]
    static let chanceFasterFormat = "Aqui a chance de melhora é de %d%%."
    static let chanceSlowerFormat = "Aqui a chance de piora é de %d%%."
    static let conditions = "O primeiro minuto de cada bloco fica fora da FC, que ainda está subindo. O vento é descontado. O calor não, e um mês mais quente esconde parte da melhora."
    static let fadeLimitFormat = "Até %d%% de perda é bom."
    static let fadeMeaningFormat = "É quanto a FC sobe, no mesmo ritmo, do km 3–8 para o km 10–15, pelo valor do meio dos %d últimos longões."
    static let fadeDecision = "O começo do treino fica de fora, porque a FC ainda está subindo. O limite de 5% é uma referência usada por treinadores. A tela não diz que o fôlego melhorou ou piorou, porque ele muda muito de um longão para outro: calor, vento e subida entram na conta."
    static let empty = "Sem treinos deste tipo no período."
    static let sourceNote = "por treino, com a média do período"

    static let numberSize: CGFloat = 34
    static let beforeSize: CGFloat = 24
    static let detailBeforeSize: CGFloat = 34
    static let compactHeight: CGFloat = 92
    static let fullHeight: CGFloat = 240
    static let dotSize: CGFloat = 18
    static let currentDotSize: CGFloat = 70
    static let fadeDotSize: CGFloat = 50
    static let lineWidth: CGFloat = 2
    static let dash: [CGFloat] = [5, 4]
    static let dotOpacity = 0.6
    static let monthMarks = 4
    static let paceMarks = 4
    static let pacePadding = 2.0
    static let fadePadding = 1.0
}
