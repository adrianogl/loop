import Foundation

enum AppleTextConstants {
    static let storeKey = "appleText.v1"
    static let keptTexts = 80
    static let temperature = 0.3
    static let growth = 2
    static let minimumLimit = 240
    static let wordEdges = CharacterSet(charactersIn: ".,;:!?")
    nonisolated(unsafe) static let sentenceEnd = /[.!?](?=\s)/
    static let joiningWords: Set<String> = ["e", "enquanto"]
    static let instructions = """
    Junte as frases recebidas num texto corrido em português do Brasil. Copie as palavras e os números exatamente como estão.
    Você só pode mudar a ordem das frases e ligar uma na outra com "e" ou "enquanto". Não troque, não tire e não acrescente nenhuma outra palavra.
    Não use título, lista, emoji nem exclamação.
    """
}
