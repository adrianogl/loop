import Foundation

enum DetailedNarrativeConstants {
    static let kind = "workout"
    static let keyPrefix = "loop.narrative.workout."
    static let path = "api/v1/narratives/generate"
    static let timeout: TimeInterval = 120
    static let enabledKey = "workoutNarrative.gemini"
    static let firstDayKey = "workoutNarrative.firstDay"
    static let waitKeyPrefix = "workoutNarrative.wait."
    static let attemptsKey = "workoutNarrative.attempts"
    static let storeKey = "detailed.workout.v3"
    static let backfillLimitError = "narrative_backfill_limit"
    static let alreadyGeneratedError = "narrative_already_generated"
    static let monthlyLimitError = "narrative_monthly_limit"
    static let quotaTimeZone = TimeZone(identifier: "America/Los_Angeles") ?? .gmt
    static let maxAttempts = 2
    static let recentDays = 2
    static let maxFacts = 80
    static let maxBlockFacts = 20
    static let maxBlocks = 20
    static let maxFactLength = 240
    static let maxSummaryLength = 1_500
    static let maxBlockLength = 800
    static let paragraphSeparator = "\n\n"
    static let geminiMark = "escrito pelo Gemini · números conferidos"
    static let waitingMark = "◌ o texto completo chega em cerca de 1 minuto"
    static let appMark = "texto montado pelo app"
    static let limitMark = "texto montado pelo app · limite de textos do Gemini atingido"
}

enum DetailedNarrativeFactsConstants {
    static let minimumClimb = 5
    static let kindFormat = "Tipo do treino: %@."
    static let distanceFormat = "Distância total: %@ km."
    static let plannedFormat = "Distância planejada: %@ km."
    static let workFormat = "Nos %@: %@ km, média de %@/km."
    static let paceFormat = "Pace médio: %@/km."
    static let heartRateFormat = "FC média: %d bpm."
    static let workHeartRateFormat = "FC média nos %@: %d bpm."
    static let climbFormat = "Subida total: %d m."
    static let temperatureFormat = "Temperatura: %d °C."
    static let scoreFormat = "Nota do app: %d de 100."
    static let readinessFormat = "Prontidão do dia: %d de 100."
    static let previousFormat = "Treino parecido anterior, de %d dias antes: pace de %@/km."
    static let previousPaceFormat = "Pace %d segundos por km %@ que nesse treino anterior."
    static let previousPaceSame = "Mesmo pace desse treino anterior."
    static let previousHeartRateFormat = "FC média %d bpm %@ que nesse treino anterior."
    static let previousHeartRateSame = "Mesma FC média desse treino anterior."
    static let faster = "mais rápido"
    static let slower = "mais lento"
    static let lower = "mais baixa"
    static let higher = "mais alta"
    static let longestFormat = "Maior distância entre os treinos desse tipo dos últimos %d dias, %@ km a mais que a segunda maior."
    static let driftFormat = "A FC subiu %d%% para o mesmo pace da primeira para a segunda metade."
    static let driftNone = "A FC não subiu para o mesmo pace da primeira para a segunda metade."
    static let pausesPrefix = "Paradas (duração em minutos e segundos): "
    static let pauseFormat = "%@ no km %d"
    static let noPauses = "Sem paradas."
    static let kilometerPacePrefix = "Pace de cada km: "
    static let kilometerHeartRatePrefix = "FC média de cada km, em bpm: "
    static let kilometerClimbPrefix = "Subida dos km com desnível, em metros: "
    static let kilometerDescentPrefix = "Descida dos km com desnível, em metros: "
    static let kilometerFormat = "km %d %@"
    static let easyFormat = "%@ a %@/km."
    static let stridesFormat = "Strides (acelerações curtas): %@."
    static let repeatsFormat = "%d %@ de %@."
    static let repeatsUnsizedFormat = "%d %@."
    static let targetFormat = "Alvo: %@."
    static let averageFormat = "Média: %@/km."
    static let onTargetFormat = "No alvo, contando até 3%% mais rápido: %d de %d."
    static let repeatPacePrefix = "Pace de cada um, em ordem: "
    static let repeatHeartRatePrefix = "FC média de cada um, em ordem, em bpm: "
    static let restPrefix = "Recuperação depois de cada um, em minutos e segundos: "
    static let lapPacePrefix = "Pace de cada volta do bloco: "
    static let ordinalFormat = "%dº %@"
    static let unfinishedFormat = "%dº não foi completado: %@ de %@."
    static let itemSeparator = ", "
}

enum DetailedNarrativeFallbackConstants {
    static let minimumPaceRange = 5
    static let minimumClimb = 10.0
    static let averageFormat = "O pace médio foi de %@/km em %@ km."
    static let workFormat = "Foram %@ km no total, com %@ km nos %@ a %@/km."
    static let onTargetAllFormat = "Todos os %d %@ saíram no alvo."
    static let onTargetFormat = "%d de %d %@ saíram no alvo."
    static let onTargetNoneFormat = "Nenhum dos %d %@ saiu no alvo."
    static let workHeartRateFormat = "A FC média nos %@ foi de %d bpm."
    static let slowestClimbFormat = "O km %d subiu %d m e saiu a %@/km, o mais lento."
    static let slowestFormat = "O km %d foi o mais lento, a %@/km."
    static let steadyFormat = "Todos os km ficaram entre %@ e %@/km."
    static let heartRateFormat = "A FC foi de %d para %d bpm do começo ao fim."
    static let easyFormat = "Você rodou %@ a %@/km"
    static let easyHeartRateFormat = ", com FC média de %d bpm"
    static let easyStridesFormat = ", e fez %@ de strides"
    static let onlyStridesFormat = "Você fez %@ de strides"
    static let singleFormat = "Você fez %@ a %@/km"
    static let singleOnTarget = ", no alvo"
    static let singleOffTarget = ", fora do alvo"
    static let seriesFormat = "A média foi de %@/km."
    static let extremesFormat = "O mais rápido foi o %dº, a %@/km, e o mais lento foi o %dº, a %@/km."
    static let seriesHeartRateFormat = "A FC média passou de %d bpm no primeiro para %d bpm no último."
    static let seriesHeartRateSameFormat = "A FC média foi de %d bpm no primeiro e no último."
    static let period = "."
}
