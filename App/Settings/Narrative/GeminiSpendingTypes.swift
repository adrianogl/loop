import Foundation

enum GeminiCreditStatus: Equatable {
    case available, low, spent, expired
}

struct GeminiSpending: Equatable {
    var month = GeminiMonth()
    var balance: GeminiCreditBalance?
    var conversationLimit = false
    var monthLimit = false
    var monthName = ""
    var nextMonthName = ""
}
