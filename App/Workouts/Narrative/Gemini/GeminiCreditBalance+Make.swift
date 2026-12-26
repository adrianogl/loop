import LoopCore

extension GeminiCreditBalance {
    init?(_ credit: GeminiCredit, spent: Int, today: String) {
        guard let day = Day(iso: credit.day) else { return nil }
        let expires = Day(year: day.year + 1, month: day.month, day: day.month == 2 && day.day == 29 ? 28 : day.day)
        self.init(purchased: credit.micros, remaining: max(credit.micros - spent, 0), expires: expires.iso, isExpired: today >= expires.iso)
    }
}
