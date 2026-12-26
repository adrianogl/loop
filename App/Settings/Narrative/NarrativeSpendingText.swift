import Foundation
import LoopCore
import RemoteSync
import WorkoutAnalysis

enum NarrativeSpendingText {
    private typealias C = NarrativeSpendingConstants

    static func money(_ value: Double) -> String {
        String(format: C.moneyFormat, value.formatted(.number.precision(.fractionLength(2)).locale(WorkoutFormat.locale)))
    }

    static func limit(_ spending: NarrativeSpending) -> String {
        String(format: C.limitFormat, money(spending.limitUsd), monthName(spending.month))
    }

    static func share(_ spending: NarrativeSpending) -> Double {
        spending.limitUsd > 0 ? min(spending.spentUsd / spending.limitUsd, 1) : 0
    }

    static func isLimitReached(_ spending: NarrativeSpending) -> Bool {
        spending.texts >= spending.textLimit || spending.spentUsd + C.worstCaseUsd > spending.limitUsd
    }

    static func limitDetail(_ spending: NarrativeSpending) -> String {
        let next = day(spending.month).map { Day(year: $0.year, month: $0.month + 1, day: 1) }
        return String(format: C.limitDetailFormat, next.map(name) ?? "")
    }

    static func creditStatus(_ credit: NarrativeCredit, limitUsd: Double, today: Day) -> NarrativeCreditStatus {
        if let expiry = Day(iso: credit.expiresOn), expiry < today { return .expired }
        if credit.remainingUsd <= 0 { return .spent }
        return credit.remainingUsd < limitUsd ? .low : .available
    }

    static func creditUsd(_ credit: NarrativeCredit, status: NarrativeCreditStatus) -> Double {
        status == .expired ? 0 : credit.remainingUsd
    }

    static func creditShare(_ credit: NarrativeCredit, status: NarrativeCreditStatus) -> Double {
        credit.totalUsd > 0 ? min(creditUsd(credit, status: status) / credit.totalUsd, 1) : 0
    }

    static func creditCaption(_ credit: NarrativeCredit, status: NarrativeCreditStatus) -> String {
        guard let expiry = Day(iso: credit.expiresOn) else { return String(format: C.creditTotalFormat, money(credit.totalUsd)) }
        let date = String(format: C.dateFormat, expiry.day == 1 ? C.firstDay : "\(expiry.day)", name(expiry), expiry.year)
        return String(format: C.creditFormat, money(credit.totalUsd), status == .expired ? C.creditExpired : C.creditExpires, date)
    }

    static func creditWarning(_ status: NarrativeCreditStatus) -> String? {
        switch status {
        case .available: nil
        case .low: C.creditLow
        case .spent: C.creditSpent
        case .expired: C.creditOver
        }
    }

    static func history(_ item: NarrativeMonth, current: String) -> String {
        guard let month = day(item.month) else { return item.month }
        let name = name(month).prefix(1).uppercased() + name(month).dropFirst()
        let title = month.year == day(current)?.year ? name : String(format: C.monthYearFormat, name, month.year)
        return item.texts == 1 ? String(format: C.historyOneFormat, title) : String(format: C.historyFormat, title, item.texts)
    }

    private static func monthName(_ month: String) -> String {
        day(month).map(name) ?? month
    }

    private static func day(_ month: String) -> Day? {
        Day(iso: month + "-01")
    }

    private static func name(_ day: Day) -> String {
        TodayConstants.months[day.month - 1]
    }
}
