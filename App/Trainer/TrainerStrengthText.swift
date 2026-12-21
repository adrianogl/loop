import Foundation
import Insights
import LoopCore

enum TrainerStrengthText {
    static let daysTitle = "Dias de força"
    static let sourceLabel = "Fonte"
    static let focusLabel = "Foco"
    static let intensityLabel = "Intensidade"
    static let durationLabel = "Duração"
    static let placeLabel = "Onde"
    static let fromTeacher = "do professor"
    static let useSuggestion = "Usar a sugestão"
    static let suggestionTitle = "Sugestão do treinador"
    static let save = "Salvar"
    static let remove = "Tirar este dia"
    static let painButton = "Algum desconforto?"
    static let painTitle = "Algum desconforto?"
    static let painHint = "O treinador evita exercícios que carregam a região até você desmarcar."
    static let swapButton = "Trocar"
    static let swapTitleFormat = "Trocar %@"
    static let swapNone = "Sem alternativa para esse exercício com o local e a dor marcados."
    static let use = "Usar"
    static let warningMark = "! "
    static let selectedMark = "✓"

    static func intensityLane(_ intensity: TrainerStrengthIntensity) -> String {
        let letter = ["L", "M", "F"][TrainerStrengthConstants.intensityOrder.firstIndex(of: intensity) ?? 0]
        return letter + " · " + intensityName(intensity).lowercased()
    }

    static func tickIntensity(_ intensity: TrainerStrengthIntensity) -> TrainerIntensity {
        switch intensity {
        case .light: .light
        case .moderate: .moderate
        case .heavy: .hard
        }
    }
    static let markedLabel = "✓ marcado"
    static let unmarkedMark = "○"
    static let moreLabel = "Mais opções"
    static let restDetailFormat = "descanso %d s"

    static func dayTitle(_ day: Day) -> String {
        let weekday = TrainerText.weekdayShort(day)
        return weekday.prefix(1).uppercased() + weekday.dropFirst() + " \(day.day)"
    }

    static func dayHeadline(_ workout: GeneratedStrengthWorkout) -> String {
        "\(focusName(workout.group)) \(placePhrase(workout.place))."
    }

    static func exercisesCount(_ count: Int) -> String {
        String(format: exercisesFormat, count) + "."
    }

    static func rowDetail(_ exercise: GeneratedExercise) -> String {
        if let replaced = exercise.replacedName { return String(format: replacedFormat, replaced) }
        return String(format: restDetailFormat, exercise.restSeconds)
    }
    static let cancel = "Cancelar"
    static let keepOriginal = "Manter original"
    static let ok = "Ok"
    static let replacedFormat = "trocado por você · era %@"
    static let restLabel = "Sem força hoje"
    static let mfitReadOnly = "Os dias do MFIT vêm do professor e não são editados aqui."
    static let minutesFormat = "%d min"
    static let exercisesFormat = "%d exercícios"
    static let upcomingTitle = "Próximos treinos de força"
    static let upcomingEmpty = "Nenhum dia do treinador nos próximos 7 dias."
    static let noPlanNote = "Sem plano do treinador, os dias de corrida forte vêm dos treinos do Garmin (assessoria). Semana de recuperação e prova só entram com plano."
    static let weekTitle = "Força da semana"
    static let mfitDaysFormat = "%@ vêm do MFIT."
    static let runPlanTitle = "Plano de corrida"
    static let runPlanBody = "Sua corrida vem do Garmin. Crie um plano quando quiser que o treinador planeje a corrida também."
    static let createRunPlan = "Criar plano de corrida"
    static let suggestedLoadFormat = "%@ kg sugerida"
    static let baseFormat = "Base: %@, %@ kg em %@"
    static let firstTime = "Primeira vez: comece leve e registre a carga"
    static let weekSection = "Esta semana"
    static let detailSeparator = " · "
    static let weekEmpty = "Nenhum treino de força nesta semana."
    static let originPlan = "plano"
    static let originMFIT = "MFIT"
    static let pendingSuggestion = "1 sugestão do treinador"
    static let planCreate = "criar"
    static let planEndedFormat = "terminou %@"
    static let menuLabel = "Mais opções"
    static let claudeArchivedReview = "Ver proposta do Claude"
    static let claudeArchivedDiscard = "Descartar proposta do Claude"

    static func weekTitle(_ session: TrainerStrengthSession) -> String {
        guard session.source == .trainer else { return session.name }
        return "\(focusName(session.group)) · \(String(format: minutesFormat, session.minutes))"
    }

    static func suggestionSummary(_ sessions: [TrainerStrengthSession]) -> String {
        let sorted = sessions.sorted { WeekStart.current.position(ofISOWeekday: $0.weekday) < WeekStart.current.position(ofISOWeekday: $1.weekday) }
        let lines = sorted.map { "\(focusName($0.group)) · \(caption($0))" }
        if let first = lines.first, lines.allSatisfy({ $0 == first }) {
            return "\(StrengthPlanText.join(sorted.map { TrainerText.weekdayName($0.weekday - 1) })): \(first)"
        }
        return zip(sorted, lines).map { "\(TrainerText.weekdayName($0.weekday - 1)): \($1)" }.joined(separator: "\n")
    }

    static func planValue(_ plan: StrengthPlan?, ended: Bool, today: Day) -> String {
        guard let plan else { return planCreate }
        if ended { return String(format: planEndedFormat, StrengthPlanText.shortDate(plan.end)) }
        if today < plan.start { return StrengthPlanText.startsOn(plan.start).lowercased() }
        return String(format: StrengthPlanText.weekFormat, plan.week(on: today), plan.totalWeeks)
    }

    static func mfitValue(_ sessions: [TrainerStrengthSession]) -> String {
        let days = WeekStart.current.sorted(Set(sessions.map(\.weekday))).map { TrainerText.weekdayName($0 - 1) }
        return "\(StrengthPlanText.mfitTeacher) · \(StrengthPlanText.join(days))"
    }

    static func sourceName(_ source: TrainerStrengthSource) -> String {
        switch source {
        case .mfit: "MFIT"
        case .trainer: "Treinador"
        }
    }

    static func chipName(_ source: TrainerStrengthSource) -> String {
        switch source {
        case .mfit: "MFIT"
        case .trainer: "Plano"
        }
    }

    static func focusName(_ group: TrainerStrengthGroup) -> String {
        switch group {
        case .upper: "Superiores"
        case .lower: "Pernas"
        case .fullBody: "Corpo inteiro"
        case .core: "Mobilidade e core"
        case .mobility: "Mobilidade"
        }
    }

    static func intensityName(_ intensity: TrainerStrengthIntensity) -> String {
        switch intensity {
        case .light: "Leve"
        case .moderate: "Moderada"
        case .heavy: "Pesada"
        }
    }

    static func placePhrase(_ place: StrengthPlace) -> String {
        switch place {
        case .gym: "na academia"
        case .home: "em casa"
        case .bodyweight: "só com o peso do corpo"
        }
    }

    static func placeName(_ place: StrengthPlace) -> String {
        switch place {
        case .gym: "Academia"
        case .home: "Casa"
        case .bodyweight: "Só peso do corpo"
        }
    }

    static func regionName(_ region: BodyRegion) -> String {
        switch region {
        case .knee: "Joelho"
        case .calfAchilles: "Panturrilha e aquiles"
        case .lowerBack: "Lombar"
        case .hip: "Quadril"
        case .shoulder: "Ombro"
        }
    }

    static func caption(_ session: TrainerStrengthSession) -> String {
        guard session.source == .trainer else { return fromTeacher }
        return [intensityName(session.intensity).lowercased(), String(format: minutesFormat, session.minutes), placeName(session.place).lowercased()].joined(separator: " · ")
    }

    static func meta(_ workout: GeneratedStrengthWorkout) -> String {
        [String(format: minutesFormat, Int(workout.estimatedMinutes.rounded())), String(format: exercisesFormat, workout.exercises.count), placeName(workout.place)].joined(separator: " · ")
    }

    static func dose(_ exercise: GeneratedExercise) -> String {
        let amount = exercise.seconds.map { "\($0) s" } ?? exercise.reps.map(String.init) ?? ""
        return "\(exercise.sets) × \(amount)\(exercise.perSide ? " cada" : "")"
    }

    static func rowDose(_ exercise: GeneratedExercise) -> String {
        let amount = exercise.seconds.map { "\($0) s" } ?? exercise.reps.map(String.init) ?? ""
        return ["\(exercise.sets) × \(amount)", exercise.weight.map { "\(kilograms($0)) kg" }].compactMap { $0 }.joined(separator: " · ")
    }

    static func load(_ exercise: GeneratedExercise) -> String? {
        if let replaced = exercise.replacedName { return String(format: replacedFormat, replaced) }
        guard let weight = exercise.weight else { return nil }
        if exercise.suggestedLoad != nil { return String(format: suggestedLoadFormat, kilograms(weight)) }
        return "\(Int(weight.rounded())) kg"
    }

    static func kilograms(_ weight: Double) -> String {
        weight.rounded() == weight ? String(Int(weight)) : String(format: "%.1f", weight).replacingOccurrences(of: ".", with: ",")
    }

    static func baseLine(_ suggestion: SuggestedLoad) -> String {
        let name = StrengthCatalog.exercise(suggestion.baseId)?.name ?? suggestion.baseId
        let date = suggestion.baseDay.flatMap(Day.init(iso:)).map { String(format: "%02d/%02d", $0.day, $0.month) } ?? "data desconhecida"
        return String(format: baseFormat, name, kilograms(suggestion.baseWeight), date)
    }

    static func adjustmentTitle(_ adjustment: StrengthAdjustment) -> String {
        switch adjustment {
        case .qualityDay: "Dia de corrida forte"
        case .recoveryWeek: "Semana de recuperação"
        case .raceWeek: "Semana da prova"
        case .raceRest: "Perto da prova"
        case .lowReadiness(let score): "Prontidão \(score) hoje"
        case .pain(let regions): "Ajustado por desconforto: " + TrainerStrengthConstants.regionOrder.filter(regions.contains).map { regionName($0).lowercased() }.joined(separator: ", ")
        }
    }

    static func adjustmentBody(_ adjustment: StrengthAdjustment) -> String {
        switch adjustment {
        case .qualityDay(let original): "Foco marcado: \(focusName(original).lowercased()). Para não cansar a perna, o treino ficou em mobilidade e core."
        case .recoveryWeek: "Menos volume esta semana: 70% das séries e da duração."
        case .raceWeek: "Até 3 dias antes da prova, só mobilidade de 15 min."
        case .raceRest: "Sem força nos 3 dias antes da prova."
        case .lowReadiness: "O treino virou mobilidade, 20 min. Volta ao normal quando a prontidão subir."
        case .pain: "Saíram os exercícios que carregam a região e entraram alternativas."
        }
    }

    static func canKeepOriginal(_ adjustment: StrengthAdjustment) -> Bool {
        switch adjustment {
        case .qualityDay, .lowReadiness: true
        default: false
        }
    }

    static func dayCaption(selected: Int, blocked: Set<Int>) -> String {
        let name = TrainerConstants.weekdayFull[selected - 1].capitalized
        guard !blocked.isEmpty else { return name }
        let taken = StrengthPlanText.join(WeekStart.current.sorted(blocked).map { TrainerConstants.weekdayFull[$0 - 1] })
        return "\(name) · \(taken) \(blocked.count == 1 ? "já tem" : "já têm") treino no plano"
    }
}
