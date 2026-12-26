import Foundation
import WorkoutAnalysis

enum DetailedAnalysisText {
    static let completionTitle = "Fez %d%% da distância planejada"
    static let completionDone = "feito"
    static let completionPlanned = "planejado"
    static let completionAverage = "Nos parecidos, a média foi %d%%."
    static let kilometersFormat = "%@ km"
    static let percentFormat = "%d%%"
    static let heartRateFormat = "%d bpm"

    static let fadeTitle = "O pace caiu a partir do km %d"
    static let fadeLevelText = "%d s/km mais lento que antes, já descontado o desnível."
    static let fadeText = "%d s/km mais lento que antes."
    static let fadeSimilar = " Nos parecidos, a queda costuma vir no km %d."
    static let rhythmTitle = "Não perdeu ritmo no fim"
    static let rhythmSlowTitle = "Segunda metade um pouco mais lenta"
    static let kmRange = "km %d–%d"
    static let kmSingle = "km %d"
    static let rhythmDriftNone = "A FC também não subiu para o mesmo pace."
    static let rhythmSimilar = "%@ outr%@ %@, %d de %d %@ antes do fim."
    static let fell = "perdeu ritmo"
    static let fellPlural = "perderam ritmo"

    static let driftTitle = "A FC subiu %d%% para o mesmo pace"
    static let driftNoneTitle = "FC estável no mesmo pace"
    static let driftCurrent = "este treino"
    static let driftAverage = "média"
    static let driftText = "Diferença entre a primeira e a segunda metade. Até %d%% é o normal num treino longo."
    static let driftNoneText = "A segunda metade custou o mesmo que a primeira."

    static let startFastTitle = "O começo rápido pesou na segunda metade"
    static let startHeldTitle = "O começo rápido não pesou desta vez"
    static let startHeldUntilTitle = "O começo rápido não pesou antes do km %d"
    static let startTitle = "Pace dos primeiros %d km"
    static let startText = "Você fez os %d primeiros km a %@/km."
    static let startFast = " %@ %d %@ que %@ mais rápido que %@/km, %@ antes do km %d."
    static let startFastOne = " %@ único %@ que começou mais rápido que %@/km %@ antes do km %d."
    static let startSlow = " Dos %d que começaram mais devagar, %@."
    static let startSlowOne = " O que começou mais devagar %@."
    static let none = "nenhum"
    static let didFall = "perdeu ritmo"
    static let didNotFall = "não perdeu ritmo"

    static let readinessLowTitle = "Prontidão baixa encurta o treino"
    static let readinessSameTitle = "A prontidão não mudou a distância"
    static let readinessHighTitle = "Prontidão baixa não encurtou o treino"
    static let readinessBelow = "abaixo de %d"
    static let readinessAbove = "%d ou mais"
    static let readinessText = "Sua prontidão era %d."
    static let readinessFewOne = " Só 1 treino abaixo de %d."
    static let readinessFew = " Só %d treinos abaixo de %d."

    static let weekHeavyTitle = "Semana pesada antes deste treino"
    static let weekWarmTitle = "Semana mais carregada antes deste treino"
    static let weekWarmLightTitle = "Semana um pouco mais carregada antes deste treino"
    static let weekEvenTitle = "Semana na média antes deste treino"
    static let weekCoolLightTitle = "Semana um pouco mais leve antes deste treino"
    static let weekCoolTitle = "Semana mais leve antes deste treino"
    static let weekLast = "%d dias antes"
    static let weekAverage = "média de %d semanas"
    static let weekAbove = "%d%% acima da média"
    static let weekBelow = "%d%% abaixo da média"
    static let weekEqual = "Igual à média"
    static let weekIntervals = ", com tiros nesses dias"

    static let hrAtPaceImprovedTitle = "A FC no mesmo pace está caindo"
    static let hrAtPaceWorseTitle = "A FC no mesmo pace está subindo"
    static let hrAtPaceStableTitle = "A FC no mesmo pace está estável"
    static let hrAtPaceText = "Tendência no pace de %@/km, em %d dias de treinos parecidos."
    static let hrAtPaceDate = "%02d/%02d"

    static let pausesNoneTitle = "Treino contínuo, sem pausas"
    static let pausesNoneText = "O treino foi contínuo por %@ km."
    static let pausesTitle = "Pausas durante o treino"
    static let pausesListText = "Foram %d pausas, nos km %@. O maior trecho contínuo teve %@ km."
    static let pausesText = "Foram %d pausas, a primeira no km %@. O maior trecho contínuo teve %@ km."
    static let pausesOneText = "Foi 1 pausa, no km %@. O maior trecho contínuo teve %@ km."

    static let repsTitle = "Consistência dos tiros"
    static let repsText = "Os %d tiros variaram cerca de %d s/km em torno da média."
    static let repsRecovery = " Na recuperação, a FC caiu %d bpm em média."

    static let goalTitle = "Meta: %@"
    static let goalStatusEnd = "."

    static let startRecommendation = "Primeiros %d km a %@/km"
    static let startReason = "Nos treinos parecidos em que o ritmo não caiu antes do km %d, os %d primeiros km saíram a %@/km. Neste, saíram a %@/km."
    static let fuelRecommendation = "Gel no km %d"
    static let fuelReason = "O pace caiu a partir do km %d."
    static let fuelLevelReason = "Descontado o desnível, o pace caiu a partir do km %d."
    static let fuelSimilar = " Nos treinos parecidos, a queda costuma vir no km %d."
    static let readinessRecommendation = "Treino forte em dia de prontidão %d ou mais"
    static let readinessReason = "Com prontidão abaixo de %d você completou em média %d%% da distância. Nos outros dias, a média foi de %d%%."
    static let weekRecommendation = "Aliviar a semana antes do treino"
    static let weekReason = "Os 7 dias antes deste treino somaram %@ km, %d%% acima da sua média semanal. Chegar com menos km nas pernas pode ajudar a segurar o ritmo."
}

enum DetailedFormat {
    static func pace(_ seconds: Double) -> String {
        WorkoutFormat.clock(seconds)
    }

    static func kilometers(_ value: Double) -> String {
        decimal(value, digits: 1)
    }

    static func decimal(_ value: Double, digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(WorkoutFormat.locale))
    }

    static func whole(_ value: Double) -> Int {
        Int(value.rounded())
    }
}
