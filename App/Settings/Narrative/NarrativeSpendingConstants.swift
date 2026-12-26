import CoreGraphics

enum NarrativeSpendingConstants {
    static let worstCaseUsd = 0.116736
    static let amountSize: CGFloat = 40
    static let barHeight: CGFloat = 8
    static let title = "Gasto do mês"
    static let moneyFormat = "US$\u{a0}%@"
    static let limitFormat = "de %@ em %@"
    static let spokenShareFormat = "%d%% do limite usado"
    static let creditTitle = "Crédito restante"
    static let creditFormat = "de %@ · %@ em %@"
    static let creditTotalFormat = "de %@"
    static let creditExpires = "vence"
    static let creditExpired = "venceu"
    static let spokenCreditFormat = "%d%% do crédito restante"
    static let creditLow = "Crédito acabando."
    static let creditSpent = "Crédito esgotado."
    static let creditOver = "Crédito vencido."
    static let creditDetail = "Sem crédito, as análises usam o texto do app."
    static let amountMinimumScale: CGFloat = 0.5
    static let texts = "Textos escritos"
    static let textsFormat = "%d de %d"
    static let average = "Média por texto"
    static let limitReached = "Limite do mês atingido."
    static let limitDetailFormat = "Até 1º de %@, as análises usam o texto do app, sem custo."
    static let history = "Meses anteriores"
    static let historyOneFormat = "%@ · 1 texto"
    static let historyFormat = "%@ · %d textos"
    static let monthYearFormat = "%@ de %d"
    static let footer = "Calculado pelo app com o preço do Google, sem impostos. A cobrança oficial fica na conta do Google."
    static let dateFormat = "%@ de %@ de %d"
    static let firstDay = "1º"
    static let failed = "Não deu para carregar o gasto"
    static let retry = "Tentar de novo"
}
