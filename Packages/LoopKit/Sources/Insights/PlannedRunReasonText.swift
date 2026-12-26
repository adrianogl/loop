import Foundation

private typealias T = TrainerEngineText

enum PlannedRunReasonText {
    static let source = "Do seu treinador, no treino enviado pela Garmin."
    static let noPace = "O treino não traz ritmo."
    static let heartRateOnly = "O treino não traz ritmo, só a faixa de FC."
    static let unknownPurpose = "O treino enviado não diz o objetivo. Na dúvida, pergunte ao seu treinador."

    static func purpose(_ kind: TrainerDayKind?) -> String {
        switch kind {
        case .threshold: "Subir o seu limiar, o ritmo forte que você consegue segurar por cerca de 15 km."
        case .vo2max: "Aumentar o VO2 máx, o quanto de oxigênio o seu corpo consegue usar em esforço forte."
        case .long: TrainerEngineReasonText.longPurpose
        case .easy, .optionalEasy: TrainerEngineReasonText.easyPurpose
        case .race: "É o dia da prova."
        case .off, nil: unknownPurpose
        }
    }

    static func threshold(_ relation: PlannedPaceRelation, pace: Double) -> String {
        let limit = "seu limiar atual, \(T.pace(pace))."
        return switch relation {
        case .within: "Fica dentro do \(limit)"
        case .faster: "É mais rápido que o \(limit)"
        case .slower: "É mais lento que o \(limit)"
        }
    }

    static func format(_ run: PlannedRun) -> String {
        guard run.isBlocks else { return continuous(run) + strides(run) }
        let size = run.blocks.count == 1 ? run.blocks.first.flatMap(size).map { "de \($0) " } ?? "" : ""
        let name = run.kind == .vo2max ? "Tiros" : "Blocos"
        let pause = pause(run.pause)
        guard let total = total(run) else { return "\(name) \(size)\(pause)".trimmingCharacters(in: .whitespaces) + "." + strides(run) }
        let text = "\(name) \(size)\(pause)somam \(total)"
        let ending = switch run.kind {
        case .threshold: " no limiar sem perder o ritmo."
        case .vo2max: run.pause == nil ? " em ritmo forte." : " em ritmo forte, com tempo para recuperar entre eles."
        default: "."
        }
        return text + ending + strides(run)
    }

    private static func continuous(_ run: PlannedRun) -> String {
        if run.kind == .race { return "A distância da prova, num trecho só." }
        if run.blocks.count > 1 { return "São \(run.blocks.count) trechos seguidos, sem pausa." }
        return switch run.kind {
        case .threshold: "Um trecho só, sem pausa, para segurar o limiar por mais tempo."
        case .easy, .optionalEasy: "Um trecho contínuo e leve, sem blocos nem pausas."
        default: "Um trecho contínuo, sem blocos nem pausas."
        }
    }

    private static func strides(_ run: PlannedRun) -> String {
        run.hasStrides ? " As acelerações curtas soltam a passada." : ""
    }

    private static func pause(_ pause: PlannedRunPause?) -> String {
        switch pause {
        case .standing: "com pausa parada "
        case .moving: "com pausa andando ou trotando "
        case nil: ""
        }
    }

    private static func size(_ block: PlannedRunBlock) -> String? {
        block.meters.map(T.distance) ?? block.seconds.map(duration)
    }

    private static func total(_ run: PlannedRun) -> String? {
        run.mainMeters.map(T.distance) ?? run.mainSeconds.map(duration)
    }

    private static func duration(_ seconds: Double) -> String {
        seconds.truncatingRemainder(dividingBy: 60) == 0 ? "\(Int(seconds / 60)) min" : T.restClock(seconds)
    }
}
