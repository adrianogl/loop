import CoreGraphics

enum ScoreDetailConstants {
    static let maxListedBlocks = 6
    static let maxListedParts = 3
    static let usualPosition = 0.5
    static let incompleteLimit = 95
    static let scaleThumb: CGFloat = 16
    static let scaleThumbBorder: CGFloat = 3
    static let scaleMarkWidth: CGFloat = 2
    static let scaleHeight: CGFloat = 8
    static let tableRowPadding: CGFloat = 6

    static let asPlanned = "Você fez o treino como pedido."
    static let almostAsPlanned = "Você fez o treino quase todo como pedido."
    static let onlyEfficiency = "Só a eficiência entrou na nota."
    static let asStrategy = "Você seguiu a estratégia da prova."
    static let incompleteLossFormat = "O bloco incompleto tirou %@."
    static let asGoal = "Você correu no ritmo da meta."
    static let heartRateLossFormat = "A FC fora do limite tirou %@."
    static let strategyLossFormat = "Os km fora da estratégia tiraram %@."
    static let goalLossFormat = "O ritmo mais lento que a meta tirou %@."
    static let oneBlockLossFormats = [
        "off": "Um bloco fora do ritmo tirou %@.",
        "heartRate": "Um bloco fora da FC pedida tirou %@.",
        "incomplete": "Um bloco incompleto tirou %@.",
        "missing": "Um bloco não feito tirou %@.",
    ]
    static let blocksLossFormats = [
        "off": "%d blocos fora do ritmo tiraram %@.",
        "heartRate": "%d blocos fora da FC pedida tiraram %@.",
        "incomplete": "%d blocos incompletos tiraram %@.",
        "missing": "%d blocos não feitos tiraram %@.",
    ]
    static let mixedLossFormat = "%d blocos fora do pedido tiraram %@."
    static let onePoint = "1 ponto"
    static let pointsFormat = "%d pontos"

    static let restOneFormat = "O ponto que falta é de eficiência: %@"
    static let restFormat = "Os %d pontos que faltam são de eficiência: %@"
    static let restUsual = "ela ficou perto do seu normal, que vale metade."
    static let restBetter = "ela foi melhor que o seu normal, mas menos de 5%."
    static let restWorse = "a FC ficou acima do seu normal para esse ritmo."
    static let sideUsual = "Na eficiência, ficou perto do seu normal."
    static let sideBetter = "Na eficiência, você foi melhor que o seu normal."
    static let sideWorse = "Na eficiência, a FC ficou acima do seu normal para esse ritmo."
    static let sideBest = "Na eficiência, foi pelo menos 5% melhor que o seu normal."
    static let withoutHistory = "Ainda não há outro treino igual para comparar, por isso a nota vai até 95."
    static let withoutRaces = "Ainda não há outra prova parecida para comparar, por isso a nota vai até 95."
    static let withoutHeartRate = "Sem FC, a nota vai até 95."
    static let withoutZones = "Sem as zonas de FC, a nota vai até 95."

    static let onPace = "Você correu no ritmo pedido."
    static let onHeartRate = "Você ficou na FC pedida."
    static let effortDoneFormat = "Você fez as %d repetições inteiras."
    static let effortTarget = "por esforço"
    static let someOnTargetFormat = "%d de %d blocos como pedido."
    static let singleFormat = "O bloco %@."
    static let lastFormat = "O último %@."
    static let ordinalFormat = "O %dº %@."
    static let slowerVerb = "saiu mais lento"
    static let fasterVerb = "saiu mais rápido"
    static let aboveVerb = "ficou com a FC alta"
    static let belowVerb = "ficou com a FC baixa"
    static let incompleteVerb = "ficou incompleto"
    static let missingVerb = "não foi feito"
    static let raceOnGoal = "Você correu no ritmo da meta ou mais rápido."
    static let raceSlower = "O ritmo ficou mais lento que o da meta."
    static let raceStrategyFormat = "%d de %d km a até 5 s do ritmo da estratégia."

    static let insideLimits = "A FC respeitou o limite de cada parte."
    static let aboveLimit = "A FC passou do máximo em parte do treino."
    static let belowLimit = "A FC ficou abaixo do mínimo em parte do treino."
    static let outsideRange = "A FC saiu da faixa pedida em parte do treino."
    static let incompletePart = "Bloco incompleto não conta como dentro da faixa."
    static let usualFormat = "Neste ritmo, sua FC costuma ser %d. Neste treino, foi %d."
    static let nextTime = "Entra quando houver outro treino igual."
    static let nextRace = "Entra quando houver outra prova de distância parecida."

    static let executionColumns = ["bloco", "pedido", "feito"]
    static let raceColumns = ["", "meta", "feito"]
    static let intentColumns = ["parte", "limite", "sua FC"]
    static let efficiencyColumns = ["treino", "pace", "FC", "FC neste ritmo"]
    static let executionNote = "Cada bloco pesa pelo tempo que dura. Até 3% mais rápido ainda conta como no ritmo."
    static let heartRateExecutionNote = "Cada bloco pesa pelo tempo que dura."
    static let effortNote = " Repetição curta sem pace conta pelo que foi feito, porque a FC não sobe a tempo."
    static let shortNote = " Bloco curto, como stride, fica de fora."
    static let headwindNote = " O vento contra foi descontado."
    static let descentNote = " Na descida, mais rápido conta como no ritmo."
    static let raceNote = "Com 10% mais lento que a meta, esta parte zera."
    static let halfWeightNote = "Aquecimento e desaquecimento pesam metade do tempo deles."
    static let minimumNote = "O mínimo é o começo da Z2: abaixo dele, o esforço foi leve demais."
    static let maximumNote = "O máximo é o fim da Z2."
    static let usualNoteFormat = "Seu normal é o meio dos treinos anteriores %@, até 4."
    static let sameName = "de mesmo nome"
    static let sameDistance = "de distância parecida"
    static let usualRaceNote = "Seu normal é o meio das provas anteriores de distância parecida, até 4."
    static let windNote = " O pace desconta o vento."

    static let race = "Prova"
    static let current = "este"
    static let warmup = "Aquecimento"
    static let cooldown = "Desaquecimento"
    static let groupFormat = "%d × %@"
    static let groupBlocksFormat = "%d blocos"
    static let numberedFormat = "%dº · %@"
    static let blockFormat = "Bloco %d"
    static let singleBlock = "Bloco"
    static let rangeFormat = "%@–%@"
    static let minimumFormat = "mín. %d"
    static let maximumFormat = "máx. %d"
    static let heartRateRangeFormat = "%d–%d"
    static let missingValue = "–"
    static let slow = "lento"
    static let fast = "rápido"
    static let high = "alta"
    static let low = "baixa"
    static let incomplete = "incompleto"
    static let missing = "não feito"
    static let onTargetAccessibility = "no alvo"
    static let columnSeparator = ": "
    static let zeroPoints = "0 ponto"
    static let usual = "seu normal"
    static let fullPoints = "25 pontos"
    static let heartRateFormat = "FC %d"
    static let ofMaximumFormat = "%@ de %d"
    static let limitSuffix = ", com limite de 95"
}
