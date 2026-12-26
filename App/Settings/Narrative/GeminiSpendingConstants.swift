import CoreGraphics

enum GeminiSpendingConstants {
    static let title = "Gasto do mês"
    static let limitFormat = "de %@ em %@"
    static let spokenShareFormat = "%d%% do limite usado"
    static let moneyFormat = "US$\u{a0}%@"
    static let usesTitle = "Por uso"
    static let useTitles: [GeminiUse: String] = [
        .conversation: "Conversa", .workout: "Análise de treino", .plan: "Análise de plano", .closing: "Fechamentos",
    ]
    static let oneQuestionFormat = "1 pergunta · até %@ por mês"
    static let questionsFormat = "%d perguntas · até %@ por mês"
    static let noQuestionFormat = "nenhuma pergunta neste mês · até %@ por mês"
    static let oneTextFormat = "1 texto · %@"
    static let textsFormat = "%d textos · %@ cada"
    static let noText = "nenhum texto neste mês"
    static let spokenUseFormat = "%d%% do gasto do mês"
    static let conversationLimit = "Limite da conversa atingido."
    static let conversationLimitDetailFormat = "Até 1º de %@, quem responde é a Apple Intelligence. As análises seguem no Gemini."
    static let monthLimit = "Limite do mês atingido."
    static let monthLimitDetailFormat = "Até 1º de %@, quem escreve e responde é a Apple Intelligence."
    static let creditTitle = "Crédito restante"
    static let creditFormat = "de %@ · vence em %@"
    static let creditExpiredFormat = "de %@ · venceu em %@"
    static let spokenCreditFormat = "%d%% do crédito restante"
    static let creditLow = "Crédito acabando."
    static let creditSpent = "Crédito esgotado."
    static let creditExpired = "Crédito vencido."
    static let creditDetail = "Sem crédito, quem escreve e responde é a Apple Intelligence."
    static let creditAdd = "Informar crédito comprado"
    static let creditEdit = "Alterar crédito"
    static let creditAmount = "Valor em dólares"
    static let creditAmountPlaceholder = "Valor em US$"
    static let creditDay = "Data da compra"
    static let creditSave = "Salvar"
    static let creditRemove = "Remover"
    static let texts = "Textos escritos"
    static let textsLimitFormat = "%d de %d"
    static let footer = "Calculado pelo app com o preço do Google, sem impostos. A cobrança oficial fica na conta do Google."
    static let dateFormat = "%@ de %@ de %d"
    static let firstDay = "1º"
    static let amountSize: CGFloat = 40
    static let amountMinimumScale: CGFloat = 0.5
    static let barHeight: CGFloat = 8
    static let useSpacing: CGFloat = 4
    static let maxCreditDollars = 10_000.0
}
