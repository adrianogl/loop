import Foundation

enum PageTextConstants {
    static let storeKey = "page.v1"
    static let maxPartLength = 700
    static let retrySeconds: TimeInterval = 300
    static let topicCount = 3
    static let relativeDayPattern = #"\b(hoje|amanhã|ontem)\b"#
    static let climbPattern = #"\b(subid|ladeir|morro|altimetri|desnível)"#
    static let topicField = "topics"
    static let partField = "parts"
    static let topicRule = "\"topics\": 3 tópicos, do mais importante para o menos. \"title\" é a conclusão, uma frase de até 8 palavras com ponto final. \"detail\" tem até 2 frases curtas com o número que a sustenta. \"mark\" é \"good\" para o que está bem, \"standout\" para o destaque e \"attention\" para o que pede cuidado."
    static let partRule = "\"parts\": um texto para cada item de \"parts\" recebido, com o mesmo \"part\". Siga o \"guide\" de cada um."
    static let noDateRule = "Não escreva nome de prova, cidade nem data. Também não escreva \"hoje\", \"amanhã\" ou \"ontem\"."
    static let roles: [PageKind: String] = [
        .week: "Você é um treinador de corrida e explica ao corredor a semana de treino que acabou de fechar.",
        .evolution: "Você é um treinador de corrida e explica ao corredor por que a forma dele mudou no período.",
        .race: "Você é um treinador de corrida e explica ao corredor a prova que ele correu.",
        .eve: "Você é um treinador de corrida e fala com o corredor antes da largada.",
        .cycle: "Você é um treinador de corrida e avalia com o corredor o ciclo de treino que terminou.",
    ]
    static let rules: [PageKind: [String]] = [
        .week: ["Diga o que a semana mostra, não só a conta de km. O que muda na próxima semana já foi decidido pelo plano: não proponha outra coisa."],
        .evolution: ["Cada tópico trata de um assunto diferente: ritmo com o mesmo esforço, volume, força, zonas ou previsão."],
        .race: ["Compare com a meta e com a estratégia só quando estiverem nos fatos. Só fale de subida se os fatos trouxerem subida."],
        .eve: [
            "Os ritmos vêm da estratégia do app: explique, não troque. O primeiro tópico é a largada, o segundo é a parte mais difícil do percurso e o terceiro é como o corredor chega.",
            "Só fale de subida ou de percurso se os fatos trouxerem subida. Sem isso, o segundo tópico é a parte final.",
        ],
        .cycle: ["O volume do próximo ciclo já foi decidido pelas regras do plano: não proponha outro."],
    ]
}

enum WrittenMarkConstants {
    static let mixed = "escrito em parte pelo Gemini"
    static let mixedApple = "escrito em parte pela Apple Intelligence"
}
