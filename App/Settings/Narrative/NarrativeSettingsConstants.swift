enum NarrativeSettingsText {
    static let toggle = "Escrever com o Gemini"
    static let toggleDetail = "O Google escreve o texto da análise detalhada de cada corrida."
    static let sentTitle = "O que é enviado"
    static let sent = [
        "Ritmo, FC, distância, subida e paradas",
        "Alvo, nota e prontidão do dia",
        "Temperatura",
        "Comparação com treinos anteriores do mesmo tipo",
        "Km da semana e média de 4 semanas",
        "Meta de tempo, sem o nome da prova",
    ]
    static let keptTitle = "O que não é enviado"
    static let kept = [
        "Seu nome, o local e a data",
        "Treinos e dados do Apple Saúde",
        "Corridas importadas do Strava",
        "Sono e HRV",
    ]
    static let footer = "O app pede o texto das corridas da semana em que você ligou em diante; o das mais antigas, quando você abre a análise detalhada. O pedido passa pelo servidor do loop. Desligar interrompe novos envios, e os textos já escritos continuam. O Google não usa esses números para melhorar os produtos dele e guarda uma cópia por tempo limitado para detectar abuso."
}
