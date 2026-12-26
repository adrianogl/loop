import Foundation
import Insights
import LoopCore

enum TrainerAskedChangeReader {
    private typealias C = TrainerAskedChangeConstants

    static func days(workouts: [TrainerWorkout], today: Day, isVisible: (Day) -> Bool) -> [TrainerAskedDay] {
        let start = today.isoWeekStart
        return (0 ..< C.daySpan).map { start.adding(days: $0) }.filter(isVisible).compactMap { day in
            workouts.first { $0.day == day }.map { workout in
                let name = TrainerAdjustText.weekdayName(day) + (day == today ? ", \(C.today)" : "")
                let distance = workout.totalMeters > 0 ? ", " + TrainerText.distance(workout.totalMeters) : ""
                return TrainerAskedDay(day: day, weekday: name, workout: TrainerText.kindName(workout.kind) + distance)
            }
        }
    }

    static func prompt(_ text: String, days: [TrainerAskedDay]) -> GeminiPrompt {
        let input = Input(
            days: days.enumerated().map { Input.Item(number: $0.offset + 1, day: $0.element.weekday, workout: $0.element.workout) },
            request: String(text.prefix(C.maxRequest))
        )
        return GeminiPrompt(
            instructions: C.rules.joined(separator: "\n"), input: NarrativePromptConstants.json(input),
            schema: .object([
                GeminiField(name: "action", schema: .choice(TrainerAskedAction.allCases.map(\.rawValue))),
                GeminiField(name: "days", schema: .list(.integer, min: 0, max: 2)), GeminiField(name: "question", schema: .text),
            ]),
            thinking: .low, maxOutputTokens: GeminiConstants.maxConversationOutput, timeout: C.timeout
        )
    }

    static func change(_ text: String, days: [TrainerAskedDay], today: Day) -> TrainerAskedChange? {
        guard let reply = try? JSONDecoder().decode(TrainerAskedReply.self, from: Data(text.utf8)),
              reply.days.allSatisfy({ $0 >= 1 && $0 <= days.count }) else { return nil }
        let chosen = reply.days.map { days[$0 - 1].day }
        if let category = reply.action.category {
            let from = chosen.first.map { max($0, today) }
            let until = chosen.count == 2 ? chosen.last.flatMap { last in from.flatMap { last >= $0 ? last : nil } } : nil
            return .request(category, from: from, until: until)
        }
        switch reply.action {
        case .swapDays: return chosen.count == 2 && chosen[0] != chosen[1] ? .swap(chosen[0], chosen[1]) : nil
        case .changeDay: return chosen.count == 2 && chosen[0] != chosen[1] ? .move(from: chosen[0], to: chosen[1]) : nil
        case .shorten: return chosen.count == 1 ? .edit(chosen[0]) : nil
        case .lightWeek: return .lightWeek((chosen.first ?? today).isoWeekStart)
        default:
            let question = DetailedNarrativeCheck.clean(reply.question)
            let isValid = !question.isEmpty && question.count <= C.maxQuestion && question.rangeOfCharacter(from: .decimalDigits) == nil
            return isValid ? .question(question) : nil
        }
    }

    private struct Input: Encodable {
        struct Item: Encodable {
            let number: Int
            let day: String
            let workout: String
        }

        let days: [Item]
        let request: String
    }
}
