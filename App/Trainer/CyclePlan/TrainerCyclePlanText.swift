import Foundation
import Insights
import LoopCore

enum TrainerCyclePlanText {
    static let cycleSection = "Ciclo"
    static let startSection = "Começo"
    static let continuousToggle = "Ciclo contínuo"
    static let referenceCaption = "Distância que você quer melhorar"
    static let volumeLane = "Volume"
    static let qualityLane = "Treinos fortes"
    static let longLane = "Longão"
    static let startDate = "Data de início"
    static let firstWeek = "Semana 1"
    static let increase = "Aumento por ciclo"
    static let cyclePeak = "Pico deste ciclo"
    static let maximum = "Meta de longo prazo"
    static let maximumDetail = "o app sobe aos poucos, a cada ciclo"
    static let progressionHint = "Picos dos próximos quatro ciclos, se a análise liberar. No ciclo com ênfase em VO2, o pico se mantém."
    static let gain = "Ganho"
    static let cost = "Custo"
    static let reviewButton = "Revisar plano"
    static let stablePhase = "Estável"
    static let raceBeforeStart = "A prova é antes do início do plano."
    static let arrow = " → "
    static let separator = " · "

    static func info(_ focus: TrainerFocus) -> TrainerFocusInfo {
        switch focus {
        case .performance: TrainerFocusInfo(
            name: "Performance", description: "Correr mais rápido com volume crescente.", volume: "sobe cerca de 18%", quality: "limiar e VO2",
            long: "cresce aos poucos", gain: "ritmo e velocidade juntos", cost: "é o que mais cansa", bestWeeks: [12]
        )
        case .volume: TrainerFocusInfo(
            name: "Volume", description: "Acostumar o corpo a correr mais por semana.", volume: "sobe até o confortável", quality: "só limiar",
            long: "cresce com a semana", gain: "mais base para os próximos ciclos", cost: "perde um pouco de velocidade", bestWeeks: [12, 16]
        )
        case .endurance: TrainerFocusInfo(
            name: "Resistência", description: "Aguentar mais tempo sem perder ritmo no fim.", volume: "sobe até 25%", quality: "só limiar",
            long: "prioridade, com blocos", gain: "quebra menos no fim", cost: "longão toma mais tempo", bestWeeks: [12, 16]
        )
        case .speed: TrainerFocusInfo(
            name: "Velocidade", description: "Ganhar velocidade sem aumentar muito os km.", volume: "sobe até 10%", quality: "VO2 e tiros curtos",
            long: "fica estável", gain: "mais velocidade em provas curtas", cost: "resistência não avança", bestWeeks: [8]
        )
        case .maintenance: TrainerFocusInfo(
            name: "Manutenção", description: "Segurar a forma em fase corrida ou entre provas.", volume: "fica igual", quality: "um por semana",
            long: "fica estável", gain: "segura a forma com menos esforço", cost: "não evolui", bestWeeks: [8]
        )
        case .comeback: TrainerFocusInfo(
            name: "Retomada", description: "Voltar depois de uma pausa, sem pressa.", volume: "começa em 70%", quality: "só na segunda metade",
            long: "volta aos poucos", gain: "volta com menos risco de exagerar", cost: "o ritmo demora mais para voltar", bestWeeks: [8]
        )
        }
    }

    static func info(_ form: TrainerCycleForm) -> TrainerFocusInfo {
        var result = info(form.focus)
        if form.isMarathon {
            result.quality = "limiar, VO2 e ritmo de maratona"
            result.long = "cresce mais, com blocos em ritmo"
        }
        return result
    }

    static func fit(_ focus: TrainerFocus, weeks: Int) -> TrainerFocusFit? {
        switch (focus, weeks) {
        case (.performance, 8): TrainerFocusFit(
            summary: "Um bloco curto para ganhar ritmo rápido. O treino forte específico já começa na semana 6, com pouca base antes.",
            caution: "Melhor se você já vem treinando bem. Para subir mais o volume, 12 semanas."
        )
        case (.performance, 12): TrainerFocusFit(
            summary: "O ciclo mais equilibrado: 4 semanas de base, 4 subindo a carga e 4 no ritmo que você quer melhorar.",
            caution: "É o que mais cansa entre os objetivos. Cuide do sono nas semanas fortes."
        )
        case (.performance, 16): TrainerFocusFit(
            summary: "Mais base e mais semanas de limiar e VO2. O volume chega ao pico na semana 9 e fica nele até o fim.",
            caution: "São 4 meses com dois treinos fortes por semana. Se o cansaço acumular, 12 semanas rendem melhor."
        )
        case (.volume, 8): TrainerFocusFit(
            summary: "Um começo de subida. Dá tempo de criar o hábito de correr mais, mas não de chegar ao volume confortável.",
            caution: "Vale renovar o ciclo ou escolher 12 semanas para completar a subida."
        )
        case (.volume, 12): TrainerFocusFit(
            summary: "Os km sobem até perto da faixa confortável, com um treino forte por semana para segurar o ritmo.",
            caution: "A velocidade pode cair um pouco. Um ciclo de Performance depois recupera."
        )
        case (.volume, 16): TrainerFocusFit(
            summary: "A subida mais completa: dá para chegar ao fim da faixa confortável e consolidar o volume novo.",
            caution: "É o maior volume de todos. Fique de olho em dores e na rotina da semana."
        )
        case (.endurance, 8): TrainerFocusFit(
            summary: "O longão ganha um trecho em ritmo, mas quase não tem tempo de crescer.",
            caution: "Serve para um ajuste rápido. Para quebrar menos no fim, prefira 12 ou 16 semanas."
        )
        case (.endurance, 12): TrainerFocusFit(
            summary: "O longão cresce e o trecho em ritmo avança até os blocos, com um limiar na semana para sustentar o ritmo.",
            caution: "Reserve tempo no dia do longão e deixe os dois dias seguintes leves."
        )
        case (.endurance, 16): TrainerFocusFit(
            summary: "O longão cresce sem pressa e tem mais semanas para repetir os blocos em ritmo.",
            caution: "É a opção que mais ocupa o fim de semana, por 4 meses."
        )
        case (.speed, 8): TrainerFocusFit(
            summary: "Curto e intenso: tiros e VO2 com os km quase estáveis. É o tempo em que a velocidade mais responde.",
            caution: "Exige panturrilha e posterior em dia. Não pule o aquecimento."
        )
        case (.speed, 12): TrainerFocusFit(
            summary: "A velocidade ganha mais semanas, mas a maior parte do avanço costuma vir antes do fim.",
            caution: "Se as últimas semanas ficarem pesadas, troque o foco para Manutenção."
        )
        case (.speed, 16): TrainerFocusFit(
            summary: "Tiro toda semana por 4 meses. O ganho tende a estacionar, e o cansaço não.",
            caution: "Prefira 8 semanas e depois um ciclo de Performance."
        )
        case (.maintenance, 8): TrainerFocusFit(
            summary: "Dois meses segurando a forma, com um treino forte por semana e os km iguais.",
            caution: "Você não evolui neste ciclo, e tudo bem: ele serve para recuperar."
        )
        case (.maintenance, 12): TrainerFocusFit(
            summary: "Três meses com a mesma carga. Bom para uma fase longa de trabalho ou viagem.",
            caution: "A partir da metade, falta estímulo novo. Troque o foco quando a rotina aliviar."
        )
        case (.maintenance, 16): TrainerFocusFit(
            summary: "Quatro meses sem progressão. A forma tende a cair um pouco até o fim.",
            caution: "Prefira 8 semanas e renove só se precisar."
        )
        case (.comeback, 8): TrainerFocusFit(
            summary: "Quatro semanas só de rodagem leve e depois o limiar volta. Você termina com cerca de 80% do volume que tinha.",
            caution: "No fim, o app segue para Performance. Se sentir dor, avise em Ajustar a semana."
        )
        case (.comeback, 12): TrainerFocusFit(
            summary: "Seis semanas leves antes do primeiro treino forte. Você termina quase no volume que tinha.",
            caution: "Boa para quem parou por mais de um mês. Em pausa curta, 8 semanas bastam."
        )
        case (.comeback, 16): TrainerFocusFit(
            summary: "Oito semanas leves antes do primeiro treino forte. Você volta ao volume que tinha na semana 13.",
            caution: "Só faz sentido depois de uma pausa bem longa."
        )
        default: nil
        }
    }

    static func isBestFit(_ focus: TrainerFocus, weeks: Int) -> Bool { info(focus).bestWeeks.contains(weeks) }

    static func fitLine(_ focus: TrainerFocus, weeks: Int) -> String {
        guard !isBestFit(focus, weeks: weeks) else { return "boa combinação" }
        let best = info(focus).bestWeeks.map(String.init).joined(separator: " ou ")
        return "este objetivo rende mais em \(best) semanas"
    }

    static func title(focus: TrainerFocus, weeks: Int) -> String { "\(info(focus).name) em \(weeks) semanas" }

    static func weeksOption(_ weeks: Int) -> String { "\(weeks) sem" }

    static func tooShort(week: Int, weeks: Int) -> String { "Você está na semana \(week), então \(weeks) semanas não dá mais." }

    static func referenceName(_ meters: Double) -> String {
        switch meters {
        case 5_000: "5 km"
        case 10_000: "10 km"
        case TrainerCyclePlanConstants.marathonMeters: "Maratona"
        default: "Meia"
        }
    }

    static func phaseName(_ phase: TrainerPhase, focus: TrainerFocus?) -> String {
        focus == .maintenance ? stablePhase : TrainerPlanPageText.capitalized(TrainerText.phaseName(phase) ?? "")
    }

    static func phaseText(_ phase: TrainerPhase, cycle: TrainerCycleSettings, hills: Bool = true) -> String? {
        switch (cycle.focus, phase) {
        case (.maintenance, _): "A mesma carga toda semana, alternando limiar e VO2\(hills ? ", um deles em subida" : "")."
        case (.performance, .base): "Limiar\(hills ? ", subidas" : "") e tiros curtos, enquanto o corpo se acostuma ao volume. Ainda sem VO2."
        case (.performance, .build): "Entra o VO2, com tiros de até 1,2 km."
        case (.performance, .specific): specificText(cycle.referenceMeters)
        case (.volume, .base): "Limiar curto e muita rodagem leve."
        case (.volume, .build): "A maior parte da subida de km acontece aqui."
        case (.volume, .specific): "O corpo se firma no volume novo."
        case (.endurance, .base): "O longão ainda é quase todo leve. Um deles termina mais forte."
        case (.endurance, .build): "O longão cresce, e um deles ganha um final forte."
        case (.endurance, .specific): "O maior longão do ciclo. Se os anteriores saíram bem, entram os blocos em ritmo."
        case (.speed, .base): "\(hills ? "Subidas" : "Tiros curtos") e limiar se revezam na terça. O VO2 já entra, com tiros de até 1,2 km."
        case (.speed, .build): "VO2 com tiros mais longos."
        case (.speed, .specific): "VO2 no maior volume, com limiar para sustentar."
        case (.comeback, .base): "Só rodagem leve."
        case (.comeback, .build): "Longão cresce e o limiar volta curto."
        case (.comeback, .specific): "Limiar toda semana, sem VO2."
        default: nil
        }
    }

    private static func specificText(_ meters: Double?) -> String {
        switch meters {
        case 5_000: "VO2 no maior volume, perto do ritmo de 5 km."
        case 21_097.5: "Limiar contínuo e final forte no longão, perto do ritmo de meia."
        case TrainerCyclePlanConstants.marathonMeters: "Longão grande e ritmo de maratona, com limiar e VO2."
        default: "Limiar longo e VO2, perto do ritmo de 10 km."
        }
    }

    static func ending(_ cycle: TrainerCycleSettings) -> String {
        guard cycle.continuous else { return "O plano termina na semana \(cycle.weeks), e você cria o próximo." }
        let focus = cycle.focus == .comeback ? " em Performance" : ""
        return "Ao terminar, o próximo ciclo começa\(focus)\(focus.isEmpty ? "" : ",") com o volume ajustado pela análise."
    }

    static func volume(start: Double, peak: Double) -> String {
        guard peak > start else { return "Mantém \(kilometers(start)), com recuperação a cada 4 semanas." }
        return "Sobe de \(TrainerText.kilometersNumber(start)) para \(kilometers(peak)) em degraus: três semanas no mesmo volume, uma leve e então sobe."
    }

    static func kilometers(_ meters: Double) -> String { "\(TrainerText.kilometersNumber(meters)) km" }

    static func wholeKilometers(_ meters: Double) -> String {
        kilometers((meters / TrainerConstants.metersPerKilometer).rounded() * TrainerConstants.metersPerKilometer)
    }

    static func peaks(_ values: [Double]) -> String {
        values.map(TrainerText.kilometersNumber).joined(separator: arrow) + " km"
    }

    static func range(_ first: Day, _ last: Day) -> String { "\(date(first)) a \(date(last))" }

    static func date(_ day: Day) -> String { day.dayMonth }

    static func weekdayDate(_ day: Day) -> String {
        "\(TrainerConstants.weekdayFull[TrainerText.weekday(day)]), \(date(day))"
    }

    static func startNote(start: Day, firstWeek: Day, weeks: Int) -> String {
        guard start != firstWeek else {
            return "O ciclo começa na segunda e termina em \(date(firstWeek.adding(days: weeks * TrainerConstants.weekdayCount - 1)))."
        }
        let last = firstWeek.adding(days: -1)
        let entry = start == last ? "\(date(start)) é dia de entrada, com rodagem." : "De \(date(start)) a \(date(last)) são dias de entrada, com rodagens."
        return "\(entry) As \(weeks) semanas contam a partir da segunda, \(date(firstWeek))."
    }

    static func startNote(_ start: Day) -> String { "O plano começa em \(date(start))." }

    static func cycleTitle(_ number: Int) -> String { "Ciclo \(number)" }

    static func startsIn(_ focus: TrainerFocus, start: Day) -> String { "\(info(focus).name)\(separator)começa em \(date(start))" }
}
