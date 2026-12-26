enum CoachFeedbackConstants {
    static let forbidden = ["•", "#", "*"]
    static let backedClaims = ["lesa", "machuc", "dor", "doen", "sono", "dormi"]
    static let ordinalSecond = #"(?<!\d )(?<!\bum )(?<!\bmeio )(?<!\bpor )(?<!\bcada )\bsegundo\b"#
    static let spelledCounts = [
        #"\b(\#(spelledNumbers))(\s+\w+)?\s+(\#(countedNouns))\b"#,
        #"(?<!\bcada )\b(\#(spelledNumbers)|um|uma)\s+(dos|das|de|em)\s+(\#(spelledNumbers)|\d+)\b"#,
        #"\d\s+(dos|das|de|em)\s+(\#(spelledNumbers))\b"#,
        #"\b(todos|todas|nenhum|nenhuma)\s+(os|as|dos|das)\s+(\#(spelledNumbers))\b"#,
    ]
    static let spelledNumbers = "dois|duas|tres|quatro|cinco|seis|sete|oito|nove|dez|onze|doze|treze|quatorze|catorze|quinze|dezesseis|dezessete|dezoito|dezenove|vinte|trinta|quarenta|cinquenta|sessenta|setenta|oitenta|noventa|cem|cento"
    static let countedNouns = "tiros?|km|quilometros?|metros?|minutos?|segundos?|bpm|batimentos?|blocos?|series?|treinos?|dias?|semanas?|vezes|pontos?|por cento|strides?|aceleracoes|repeticoes|voltas?|paradas?|pausas?|recuperacoes|graus|corridas?|parciais"
    static let personRule = "Fale com uma pessoa só, sempre por \"você\". Nunca escreva \"vocês\" nem \"o atleta\"."
}
