import Foundation
import LoopCore
import WorkoutAnalysis

enum GeminiSpendingText {
    private typealias C = GeminiSpendingConstants
    private typealias G = GeminiConstants

    static func money(_ micros: Int) -> String {
        String(format: C.moneyFormat, (Double(micros) / G.microsPerDollar).formatted(.number.precision(.fractionLength(2)).locale(WorkoutFormat.locale)))
    }

    static func share(_ month: GeminiMonth) -> Double { min(Double(month.micros) / Double(G.monthlyMicros), 1) }

    static func share(_ use: GeminiUse, _ month: GeminiMonth) -> Double {
        month.micros > 0 ? Double(month[use].micros) / Double(month.micros) : 0
    }

    static func caption(_ use: GeminiUse, _ month: GeminiMonth) -> String {
        let total = month[use]
        guard use == .conversation else {
            return switch total.count {
            case 0: C.noText
            case 1: String(format: C.oneTextFormat, money(total.micros))
            default: String(format: C.textsFormat, total.count, money(total.micros / total.count))
            }
        }
        let limit = money(G.conversationMonthlyMicros)
        return switch total.count {
        case 0: String(format: C.noQuestionFormat, limit)
        case 1: String(format: C.oneQuestionFormat, limit)
        default: String(format: C.questionsFormat, total.count, limit)
        }
    }

    static func status(_ balance: GeminiCreditBalance) -> GeminiCreditStatus {
        if balance.isExpired { return .expired }
        if balance.remaining <= 0 { return .spent }
        return balance.remaining < G.monthlyMicros ? .low : .available
    }

    static func remaining(_ balance: GeminiCreditBalance) -> Int { balance.isExpired ? 0 : balance.remaining }

    static func creditCaption(_ balance: GeminiCreditBalance) -> String {
        String(format: balance.isExpired ? C.creditExpiredFormat : C.creditFormat, money(balance.purchased), Day(iso: balance.expires).map(date) ?? balance.expires)
    }

    static func creditWarning(_ status: GeminiCreditStatus) -> String? {
        switch status {
        case .available: nil
        case .low: C.creditLow
        case .spent: C.creditSpent
        case .expired: C.creditExpired
        }
    }

    static func credit(_ text: String, day: Day) -> GeminiCredit? {
        let number = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let dollars = Double(number), dollars > 0, dollars <= C.maxCreditDollars else { return nil }
        return GeminiCredit(micros: Int((dollars * G.microsPerDollar).rounded()), day: day.iso)
    }

    private static func date(_ day: Day) -> String {
        String(format: C.dateFormat, day.day == 1 ? C.firstDay : "\(day.day)", TodayConstants.months[day.month - 1], day.year)
    }
}
