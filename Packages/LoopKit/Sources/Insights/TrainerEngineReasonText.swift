import Foundation

private typealias C = TrainerEngineConstants
private typealias T = TrainerEngineText

enum TrainerEngineReasonText {
    static let race = TrainerReason(
        purpose: "É o dia da prova que o plano preparou.",
        format: "A distância inteira da prova, num trecho só.",
        pace: "Da sua meta. Sem meta, do ritmo que o seu limiar indica para a distância."
    )

    static let easyPurpose = "Somar km e recuperar entre os treinos fortes."
    static let easyFormat = "Um trecho contínuo e leve, sem blocos nem pausas, para não virar mais um treino forte na semana."
    static let easyStridesFormat = "Quase tudo leve. No fim, \(C.stridesRepeats) × \(T.distance(C.stridesMeters)) de aceleração soltam a passada, com \(T.restClock(C.stridesRestSeconds)) andando entre elas para você sair descansado em cada uma."
    static let stridesPace = "As acelerações vão no ritmo dos tiros curtos, mais rápido que o de VO2, sem virar sprint."
    static let hillRunFormat = "Quase tudo leve. No fim, \(C.hillSprintRepeats) × \(T.distance(C.hillSprintMeters)) em subida dão um estímulo curto de força, sem virar outro treino forte. Volte caminhando até recuperar."
    static let hillRunPace = "Nas subidas não há ritmo: vá solto e rápido."
    static let mediumLongPurpose = "Dividir o volume da semana com o longão, para ele não carregar tudo sozinho."
    static let mediumLongFormat = "É uma corrida mais longa no meio da semana, toda leve e de no máximo 75 min. Os km a mais saem das outras rodagens."
    static let optionalPurpose = "Somar km leves nos dias em que você está recuperado."
    static let optionalFormat = "É mais curta que a rodagem normal, com no máximo 50 min. Só vale com prontidão de \(C.optionalReadiness) ou mais."

    static let thresholdPurpose = "Subir o seu limiar, o ritmo forte que você consegue segurar por cerca de 15 km. Quando ele melhora, os outros ritmos do plano melhoram junto."
    static let longPurpose = "Aumentar a sua resistência, para você aguentar mais tempo correndo."
    static let longSteady = "É a corrida mais longa da semana, toda leve. O tamanho acompanha os km da semana e não passa de 150 min."
    static let longStrongPurpose = "Aumentar a sua resistência e treinar correr forte com as pernas cansadas."
    static let longRacePurpose = "Ensaiar o ritmo da prova com as pernas cansadas."
    static let longMarathonPurpose = "Aumentar a sua resistência e se acostumar a voltar ao ritmo forte já cansado."
    static let longMarathonPace = "Os blocos vão no seu ritmo de maratona, calculado pelo limiar."
    static let longStrongPace = "O trecho forte vai até o seu ritmo de maratona, calculado pelo limiar."
    static let longGoalPace = "O trecho forte vai até o pace da sua meta mais \(Int(C.goalPaceLongOffset)) s/km, sem ficar mais rápido que o seu ritmo de maratona, calculado pelo limiar."
    static let longRacePace = "Os blocos vão no ritmo da prova, nunca mais rápido que o seu limiar."

    private static let manual = "Você ajustou este ritmo à mão no plano."

    static func easyPace(isManual: Bool) -> String {
        "\(isManual ? manual : "Das suas rodagens dos últimos 90 dias, sem passar do ritmo leve máximo que o seu limiar indica.") Se a FC passar da Z2, diminua."
    }

    static func longPace(isManual: Bool) -> String { "\(longSource(isManual)) Na parte leve, se a FC passar da Z2, diminua." }

    static func longEasyPace(isManual: Bool) -> String { "\(longSource(isManual)) Se a FC passar da Z2, diminua." }

    private static func longSource(_ isManual: Bool) -> String {
        isManual ? manual : "Dos seus longões dos últimos 90 dias, sem passar do ritmo leve máximo que o seu limiar indica."
    }

    static func thresholdPace(isManual: Bool, isFractioned: Bool, blockPaces: [Double]) -> String {
        let source = isManual ? manual : "É o seu limiar atual, medido nos seus últimos treinos de limiar ou estimado pela previsão de 10 km."
        if let last = blockPaces.last, Set(blockPaces.map { $0.rounded() }).count > 1 {
            let list = "\(blockPaces.dropLast().map(T.pace).joined(separator: ", ")) e \(T.pace(last))/km"
            return "\(source) Na ordem, os blocos saem a \(list)."
        }
        return isFractioned ? "\(source) Como os blocos são de até 2 km e têm pausa, saem 5 s/km mais rápidos." : source
    }

    static func threshold(_ blocks: [TrainerQualityBlock], rests: [Double]) -> String {
        guard !rests.isEmpty else {
            return "Um trecho só de \(T.kilometers(meters(blocks))), sem pausa, para você se acostumar a segurar o limiar por mais tempo. Ele reveza com os treinos em blocos."
        }
        let shape = blocks.count > 1
            ? "\(T.sessionLabel(blocks)): os blocos encurtam conforme o cansaço chega. No total são \(T.kilometers(meters(blocks))) no limiar."
            : "\(T.sessionLabel(blocks)) somam \(T.kilometers(meters(blocks))) no limiar."
        return "\(shape) \(pause(rests)), para você manter o ritmo até o último bloco."
    }

    static func progressiveThreshold(_ blocks: [TrainerQualityBlock], rest: Double?) -> String {
        "\(T.sessionLabel(grouped(blocks))), cada bloco 5 s/km mais rápido que o anterior, para você aprender a acelerar cansado.\(standing(rest))"
    }

    static func racePace(_ blocks: [TrainerQualityBlock], rest: Double?) -> TrainerReason {
        TrainerReason(
            purpose: "Acostumar o corpo ao ritmo que você vai usar na prova.",
            format: "\(T.sessionLabel(blocks)) somam \(T.kilometers(meters(blocks))) no ritmo da prova. O total cresce aos poucos, até 70% da distância ou 20% da semana.\(standing(rest))",
            pace: "Do ritmo que o seu limiar indica para a distância e, quando há meta, também dela. Nunca fica mais rápido que o limiar."
        )
    }

    static func referencePace(_ blocks: [TrainerQualityBlock], rest: Double?) -> TrainerReason {
        TrainerReason(
            purpose: "Treinar perto do ritmo que você quer melhorar.",
            format: "\(T.sessionLabel(blocks)) somam \(T.kilometers(meters(blocks))) no ritmo da distância que você escolheu no plano.\(standing(rest))",
            pace: "Do seu limiar atual. O app calcula o ritmo que ele indica para essa distância."
        )
    }

    static func goalPace(_ blocks: [TrainerQualityBlock], rest: Double?, pace: Double?, isLongRace: Bool) -> TrainerReason {
        TrainerReason(
            purpose: "Aguentar cada vez mais tempo num ritmo próximo do da sua meta.",
            format: "\(T.sessionLabel(blocks))\(pace.map { " a \(T.pace($0))/km" } ?? ""). O bloco só cresce quando o treino anterior fecha no alvo.\(standing(rest))",
            pace: isLongRace
                ? "Do pace da sua meta, sem ficar mais rápido que o seu limiar. O treino entra no plano quando o limiar está a no máximo 5 s/km da meta."
                : "Do ritmo que o seu limiar indica para a distância. Ele se aproxima do da meta na fase específica, sem ficar mais rápido que o limiar. O treino entra no plano quando o limiar está a no máximo 5 s/km da meta."
        )
    }

    static func vo2(_ blocks: [TrainerQualityBlock], rests: [Double], workSeconds: Double?, hasStrides: Bool, closing: TrainerReasonClosing?, isManual: Bool) -> TrainerReason {
        var format = "\(T.sessionLabel(blocks)) somam \(T.kilometers(meters(blocks))) em ritmo forte. \(vo2Shape(blocks))"
        if let rest = rests.first {
            let isShort = workSeconds.map { rest < $0 } ?? false
            format += " \(pause(rests))\(isShort ? ", menos que o tiro, para o esforço continuar alto" : "")."
        }
        if hasStrides { format += " Os \(C.vo2StridesRepeats) × \(T.distance(C.vo2StridesMeters)) do começo fazem parte do aquecimento." }
        if let closing {
            format += " Os \(closing.block.repeats) × \(T.distance(closing.block.meters)) do fim treinam correr rápido e relaxado"
            format += (closing.restSeconds.map { ", com \(T.restClock($0)) andando ou trotando leve entre eles" } ?? "") + "."
        }
        var pace = isManual ? manual : "Do seu limiar atual. O app calcula o ritmo de 5 km que ele indica e tira 5 s/km."
        if let closing, let faster = closing.fasterSeconds {
            pace += " Os \(T.distance(closing.block.meters)) saem \(Int(faster.rounded())) s/km mais rápidos que os tiros de VO2."
        }
        return TrainerReason(
            purpose: "Aumentar o VO2 máx, o quanto de oxigênio o seu corpo consegue usar em esforço forte.", format: format, pace: pace
        )
    }

    static func shortReps(_ blocks: [TrainerQualityBlock], rest: Double?, isManual: Bool) -> TrainerReason {
        let pause = rest.map { " A pausa de \(T.restClock($0)), andando ou trotando leve, é longa de propósito: você recupera e o próximo sai tão bom quanto o anterior." } ?? ""
        return TrainerReason(
            purpose: "Correr mais rápido gastando menos energia, com a passada solta.",
            format: "\(T.sessionLabel(blocks)): tiros curtos, para você correr rápido sem perder a técnica.\(pause)",
            pace: "\(isManual ? manual : "Do seu limiar atual, que define o ritmo de VO2.") \(rest == nil ? "O tiro curto sai um pouco mais rápido." : "O tiro curto sai 6 s mais rápido a cada 400 m, ou 15 s/km.")"
        )
    }

    static func hills(_ blocks: [TrainerQualityBlock]) -> TrainerReason {
        TrainerReason(
            purpose: "Ganhar força e melhorar a mecânica da corrida, com menos impacto que o tiro no plano.",
            format: "\(T.sessionLabel(blocks)) em subida de 4% a 6%, na rua ou na esteira. Na volta, desça trotando leve ou andando.",
            pace: "Não tem ritmo. Suba em esforço forte."
        )
    }

    static func fartlek(_ block: TrainerQualityBlock) -> TrainerReason {
        TrainerReason(
            purpose: "Mexer no ritmo sem fazer mais um treino forte na semana.",
            format: "\(block.repeats) × \(T.distance(block.meters)) fortes, com \(T.distance(block.meters)) leves entre eles, em semanas alternadas. Só vale com prontidão de \(C.optionalReadiness) ou mais. Abaixo disso, faça a mesma distância leve.",
            pace: "O trecho forte fica no meio do caminho entre o seu limiar e o ritmo de VO2. O trecho leve é o da rodagem."
        )
    }

    static func longBlocks(count: Int, rest: Double?) -> String {
        let pause = rest.map { "pausas de \(T.restClock($0))" } ?? "pausas curtas"
        return "Dividido em \(count) blocos, com \(pause) para beber e tomar gel. A cada longão bom os blocos crescem, até ele ficar contínuo."
    }

    static func longStrong(meters: Double, isProgressive: Bool) -> String {
        isProgressive
            ? "A maior parte é leve. Os últimos \(T.kilometers(meters)) aceleram a cada km."
            : "A maior parte é leve. Os últimos \(T.kilometers(meters)) são fortes, num ritmo só."
    }

    static func longRace(_ blocks: [TrainerQualityBlock]) -> String {
        "Começa leve e termina com \(T.sessionLabel(blocks)) no ritmo da prova, com \(T.kilometers(C.racePaceLongJogMeters)) leve entre os blocos."
    }

    static func longMarathonBlocks(_ blocks: [TrainerQualityBlock]) -> String {
        "A maior parte é leve. No fim, \(T.sessionLabel(blocks)) mais fortes, com \(T.kilometers(C.racePaceLongJogMeters)) leve entre eles, para o longão nunca ficar inteiro nesse ritmo."
    }

    private static func standing(_ rest: Double?) -> String {
        rest.map { " Entre os blocos, \(T.restClock($0)) parado." } ?? ""
    }

    private static func pause(_ rests: [Double]) -> String {
        guard let shortest = rests.min(), let longest = rests.max(), shortest < longest else {
            return "A pausa é de \(T.restClock(rests.first ?? 0)), parado"
        }
        return "As pausas vão de \(T.restClock(shortest)) a \(T.restClock(longest)), parado"
    }

    private static func grouped(_ blocks: [TrainerQualityBlock]) -> [TrainerQualityBlock] {
        blocks.reduce(into: []) { result, block in
            if let last = result.last, last.meters == block.meters { result[result.count - 1].repeats += block.repeats } else { result.append(block) }
        }
    }

    private static func meters(_ blocks: [TrainerQualityBlock]) -> Double {
        blocks.reduce(0) { $0 + Double($1.repeats) * $1.meters }
    }

    private static func vo2Shape(_ blocks: [TrainerQualityBlock]) -> String {
        if blocks.count > 1 { return "Os tiros encurtam para você segurar o ritmo já cansado." }
        switch blocks.first?.meters ?? 0 {
        case ..<600: return "Tiros curtos treinam também velocidade e economia, porque cada um dura pouco."
        case ..<1_000: return "São mais repetições no mesmo ritmo, com a recuperação mais curta."
        case ..<1_500: return "O tiro de cerca de 1 km é o formato base deste treino."
        default: return "Cada tiro longo deixa você mais tempo perto do VO2 máx."
        }
    }
}
