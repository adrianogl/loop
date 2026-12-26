import Foundation
import Insights
import LoopCore

enum StrengthPageText {
    private typealias C = StrengthPageConstants

    static let fromTeacher = "Do seu professor."
    static let fromPlan = "Do seu plano."
    static let fromClaude = "Do Claude."
    static let mfitOrigin = "MFIT · na ordem do professor"
    static let trainer = "Treinador"
    static let claude = "Claude"
    static let separator = " · "
    static let predictedTime = "tempo previsto"
    static let exercises = "exercícios"
    static let exercise = "exercício"
    static let sets = "séries"
    static let predictedVolume = "volume previsto"
    static let volume = "volume"
    static let duration = "duração"
    static let averageHR = "FC média"
    static let maxHR = "FC máx"
    static let effort = "esforço"
    static let exercisesTitle = "Exercícios"
    static let plannedExercisesTitle = "Exercícios previstos"
    static let musclesTitle = "Músculos"
    static let summaryTitle = "Resumo"
    static let bodyweight = "peso corporal"
    static let bodyweightShort = "corpo"
    static let noLoad = "sem carga"
    static let noValue = "–"
    static let sequenceNoRest = "em sequência, sem descanso no fim da volta"
    static let loadingSets = "Buscando as séries na Garmin. A lista mostra o que o professor passou."
    static let failedSets = "Não deu para buscar as séries na Garmin agora. A lista mostra o que o professor passou."
    static let missingSets = "As séries deste treino não foram registradas. A lista mostra o que o professor passou."
    static let correctHint = "Toque numa série para corrigir repetições e carga."
    static let noSetsDone = "Nenhuma série registrada"
    static let otherExercises = "Outros exercícios"
    static let unchanged = "sem mudança"
    static let nextTitle = "Próximo treino"
    static let recorded = "séries gravadas no relógio"
    static let recordedAsStrength = "gravado como atividade de força na Garmin"
    static let completedInMFIT = "concluído no MFIT"
    static let swapMark = "⇄\u{FE0E}"
    static let openMark = "›"
    static let risingMark = "↗\u{FE0E}"
    static let steadyMark = "="
    static let completeTitle = "Treino completo"
    static let asPlannedTitle = "Tudo como previsto"
    static let asPlannedDetail = "Cargas e repetições iguais às do treino previsto."

    static func title(_ text: String) -> String {
        text.replacingOccurrences(of: separator, with: ", ") + "."
    }

    static func planTitle(_ group: TrainerStrengthGroup) -> String {
        switch group {
        case .upper: "Força de superiores."
        case .lower: "Força de pernas."
        case .fullBody: "Força de corpo inteiro."
        case .core: "Mobilidade e core."
        case .mobility: "Mobilidade."
        }
    }

    static func planOrigin(_ place: StrengthPlace, week: String?, isClaude: Bool) -> String {
        [isClaude ? claude : trainer, TrainerStrengthText.placePhrase(place), week].compactMap { $0 }.joined(separator: separator)
    }

    static func minutes(_ value: Int) -> String { "\(value) min" }

    static func kilograms(_ value: Double) -> String {
        StrengthLiveText.volumeValue(value) + " kg"
    }

    static func setsDone(_ done: Int, _ planned: Int) -> String { "\(done) de \(planned)" }
    static func effortValue(_ effort: Int) -> String { "\(effort) de 10" }

    static func doneOrigin(_ source: LiveStrengthSource, hasSets: Bool, isGarminActivity: Bool) -> String {
        let name = source == .mfit ? StrengthText.mfitChip : trainer
        return name + separator + (hasSets ? recorded : isGarminActivity ? recordedAsStrength : completedInMFIT)
    }

    static func rest(_ seconds: Int) -> String {
        StrengthText.restLabel(seconds > 0 ? Double(seconds) : nil)
    }

    static func groupHeader(rest: Int, note: String?) -> String {
        let sequence = rest > 0 ? "em sequência, descanso \(rest) s no fim da volta" : sequenceNoRest
        return [note, sequence].compactMap { $0 }.joined(separator: "\n")
    }

    static func dose(_ exercise: LiveStrengthExercise, rounds: Int, instruction: String?) -> (dose: String, note: String?) {
        if let instruction, let match = plainDose(instruction) { return ("\(rounds) × \(match)", nil) }
        if exercise.kind == .timed, let seconds = exercise.seconds { return ("\(rounds) × \(seconds) s", instruction) }
        if let reps = exercise.reps { return ("\(rounds) × \(reps)", instruction) }
        return (setsCount(rounds), instruction)
    }

    private static func plainDose(_ text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: C.plainDosePattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        let part = { (index: Int) in Range(match.range(at: index), in: text).map { String(text[$0]) } }
        guard let first = part(1), let unit = part(3) else { return nil }
        return [first, part(2)].compactMap { $0 }.joined(separator: "–") + (unit.lowercased().hasPrefix("s") ? " s" : "")
    }

    static func setsCount(_ count: Int) -> String { count == 1 ? "1 série" : "\(count) séries" }

    static func muscleSets(_ sets: Double) -> String {
        let text = sets == sets.rounded() ? String(Int(sets)) : String(format: "%.1f", sets).replacingOccurrences(of: ".", with: ",")
        return text + (sets <= 1 ? " série" : " séries")
    }

    static func legSets(_ overview: StrengthMuscleOverview) -> String? {
        guard overview.sets > 0, overview.unmappedSets == 0 || overview.legSets > 0 else { return nil }
        if overview.legSets == 0 { return "Nenhuma série é de perna." }
        if overview.legSets == overview.sets { return overview.sets == 1 ? "A única série é de perna." : "Todas as séries são de perna." }
        return "\(overview.legSets) das \(overview.sets) séries \(overview.legSets == 1 ? "é" : "são") de perna."
    }

    static func unmapped(_ sets: Int) -> String {
        sets == 1 ? "1 série não entra no mapa: o exercício não tem músculo definido." : "\(sets) séries não entram no mapa: o exercício não tem músculo definido."
    }

    static func unmatched(_ count: Int) -> String {
        count == 1 ? "1 série do relógio não corresponde a nenhum exercício deste treino." : "\(count) séries do relógio não correspondem a nenhum exercício deste treino."
    }

    static func fit(_ fit: StrengthSetFit?) -> String? {
        switch fit {
        case .asPlanned: "como previsto"
        case .above: "acima do previsto"
        case .below: "abaixo do previsto"
        case nil: nil
        }
    }

    static func legend(_ fit: StrengthSetFit) -> String {
        switch fit {
        case .asPlanned: "como previsto"
        case .above: "acima"
        case .below: "abaixo"
        }
    }

    static func tileLabel(number: Int, amount: String, load: String, fit: StrengthSetFit?) -> String {
        ["Série \(number)", amount, load, self.fit(fit)].compactMap { $0 }.joined(separator: ", ")
    }

    static func amount(_ exercise: LiveStrengthExercise, set: LiveStrengthSetResult) -> String {
        if exercise.kind == .timed { return set.seconds.map { "\($0) segundos" } ?? "tempo não registrado" }
        return set.reps.map { $0 == 1 ? "1 repetição" : "\($0) repetições" } ?? "repetições não registradas"
    }

    static func nextTitle(_ workout: String) -> String {
        let prefix = C.workoutTitlePrefix
        guard workout.hasPrefix(prefix), let name = workout.dropFirst(prefix.count).split(whereSeparator: { " ·,(".contains($0) }).first else { return nextTitle }
        return nextTitle + " " + name
    }

    static func inExercise(_ name: String) -> String {
        let first = name.split(separator: " ").first.map { $0.lowercased() } ?? ""
        return (C.feminineNames.contains(first) ? "na " : "no ") + name.prefix(1).lowercased() + name.dropFirst()
    }

    static func completeDetail(sets: Int, minutes: Int?) -> String {
        let done = sets == 1 ? "A única série feita" : "As \(sets) séries feitas"
        return done + (minutes.map { $0 == 1 ? ", em 1 minuto." : ", em \($0) minutos." } ?? ".")
    }

    static func missingTitle(_ count: Int) -> String {
        count == 1 ? "Faltou 1 série" : "Faltaram \(count) séries"
    }

    static func missingDetail(_ names: [(name: String, done: Int, planned: Int)]) -> String {
        let listed = names.prefix(C.namedExercises).map { "\($0.name), \($0.done) de \($0.planned)" }
        let rest = names.count - listed.count
        return (listed + (rest > 0 ? ["mais \(rest) \(rest == 1 ? "exercício" : "exercícios")"] : [])).joined(separator: "; ") + "."
    }

    static func unidentifiedTitle(_ done: Int, _ planned: Int) -> String { "\(done) de \(planned) séries identificadas" }

    static func recordTitle(_ name: String) -> String { "Recorde " + inExercise(name) }

    static func recordDetail(_ weight: Double, gain: Double, others: Int) -> String {
        let more = others == 0 ? "" : others == 1 ? " Mais 1 exercício também subiu." : " Mais \(others) exercícios também subiram."
        return "\(StrengthText.weightLabel(weight)), \(StrengthText.weightLabel(gain)) acima do anterior." + more
    }

    static func shortTitle(_ count: Int, isTimed: Bool, name: String) -> String {
        let unit = isTimed ? "s" : count == 1 ? "repetição" : "repetições"
        return "\(count == 1 ? "Faltou" : "Faltaram") \(count) \(unit) \(inExercise(name))"
    }

    static func shortDetail(indexes: [Int], total: Int, keeps weight: Double?) -> String {
        let last = indexes.last.map { String($0 + 1) } ?? ""
        let place = indexes.count == 1
            ? (indexes[0] == total - 1 && total > 1 ? "Foi na última série." : "Foi na \(last)ª série.")
            : "Foi nas séries \(indexes.dropLast().map { String($0 + 1) }.joined(separator: ", ")) e \(last)."
        return place + (weight.map { " O próximo treino mantém \(StrengthText.weightLabel($0))." } ?? "")
    }

    static func loadTitle(_ name: String, isHeavier: Bool) -> String {
        "Carga \(isHeavier ? "acima" : "abaixo") do previsto \(inExercise(name))"
    }

    static func loadDetail(done: Double, planned: Double) -> String {
        "\(StrengthText.weightLabel(done)), contra \(StrengthText.weightLabel(planned)) previstos."
    }
}
