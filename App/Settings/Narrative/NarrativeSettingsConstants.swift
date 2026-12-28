enum NarrativeSettingsText {
    static let toggle = "Usar o Gemini"
    static let toggleDetail = "Desligado, quem escreve e responde é a Apple Intelligence."
    static let keyTitle = "Chave do Gemini"
    static let keyDetail = "Com a sua chave, o Gemini escreve as análises e responde às suas perguntas. Sem ela, quem faz isso é a Apple Intelligence."
    static let keyPlaceholder = "Cole a chave aqui"
    static let save = "Testar e salvar"
    static let saving = "Testando…"
    static let studio = "Criar chave no Google AI Studio ↗\u{FE0E}"
    static let billing = "Prefira uma chave com faturamento ativo: na gratuita, o Google pode usar o que recebe para melhorar os produtos dele. O uso é cobrado na sua conta do Google."
    static let saved = "salva na sua conta"
    static let change = "Trocar"
    static let remove = "Remover"
    static let removeSpoken = "Remover a chave do Gemini"
    static let cancel = "Cancelar"
    static let removeTitle = "Remover a chave da sua conta?"
    static let removeDetail = "A chave sai de todos os seus aparelhos. As análises e as conversas passam para a Apple Intelligence. Os textos já escritos continuam."
    static let checks: [GeminiKeyCheck: String] = [
        .rejected: "O Google não aceitou esta chave. Confira se copiou a chave inteira.",
        .noCredit: "A chave existe, mas a conta do Google está sem crédito ou sem faturamento.",
        .busy: "O Google recusou o teste por excesso de pedidos. Espere um pouco e tente de novo.",
        .unavailable: "Não deu para testar a chave agora. Tente de novo mais tarde.",
        .offline: "Sem internet. Conecte e tente de novo.",
    ]
    static let pauses: [GeminiPauseReason: String] = [
        .rejectedKey: "O Google recusou a chave. Troque a chave para voltar a usar o Gemini.",
        .noCredit: "A conta do Google está sem crédito ou sem faturamento. Por enquanto, quem escreve e responde é a Apple Intelligence.",
        .busy: "O Google pediu uma pausa. O Gemini volta em alguns minutos.",
        .unavailable: "O Gemini está fora do ar. O app tenta de novo em alguns minutos.",
    ]
    static let sentTitle = "O que vai para o Google"
    static let sent = [
        "Ritmo, FC, distância, subida e paradas",
        "Alvo, nota e prontidão do dia",
        "Temperatura",
        "Comparação com treinos anteriores do mesmo tipo",
        "Km da semana e média de 4 semanas",
        "Meta de tempo, sem o nome da prova",
        "Médias de prontidão, sono e HRV da semana e do ciclo",
        "O que você escreve nas conversas",
    ]
    static let keptTitle = "O que não vai"
    static let kept = [
        "Seu nome, o local e a data",
        "Treinos e dados do Apple Saúde",
        "Corridas importadas do Strava",
        "Sono e HRV de cada dia",
    ]
}
