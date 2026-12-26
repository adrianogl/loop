extension GeminiModel {
    var spending: GeminiSpending {
        GeminiSpending(
            month: month, balance: balance, conversationLimit: isOverLimit(.conversation, limits: [.conversationLimit, .monthLimit]),
            monthLimit: isOverLimit(.workout, limits: [.monthLimit]), monthName: monthName, nextMonthName: nextMonthName
        )
    }
}
