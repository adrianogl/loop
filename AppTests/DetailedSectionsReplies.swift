@testable import loop

enum DetailedSectionsReplies {
    private typealias Section = DetailedNarrativeReply.Section
    private typealias Block = DetailedNarrativeReply.Block

    static let all: [DetailedSectionsFixtures.Workout: DetailedNarrativeReply] = [.vo2: vo2, .limiar: threshold, .longao: long, .rodagem: easy]

    private static let vo2 = DetailedNarrativeReply(
        sections: [
            Section(part: "summary", text: "Você fez o treino como pedido e terminou melhor do que passou pelo meio. Foram 5,4 km fortes, com o 1º tiro um pouco mais rápido que o alvo e os outros dentro dele. O que mais chama a atenção é a FC, 10 bpm mais baixa que no último treino parecido."),
            Section(part: "workout", text: "Você abriu a 3:46/km, acima do ritmo pedido, e foi soltando até o 7º tiro, a 3:55/km. Essa queda é pequena e ficou dentro do alvo, mas mostra onde a série pesou.\n\nA partir do 8º o ritmo voltou, e o último saiu a 3:50/km. Quem sai rápido demais costuma perder ritmo no fim. Você perdeu no meio e recuperou, sinal de que ainda tinha reserva."),
            Section(part: "heartRate", text: "A FC subiu pouco: 155 bpm no começo, 158 no meio e 161 no fim. No mesmo ritmo do começo, os últimos tiros custaram 6 bpm a mais, o esperado numa série com pausa curta.\n\nEm tiro de 400 m a FC chega atrasada, por isso o ritmo diz mais sobre o esforço que ela."),
            Section(part: "worked", text: "O objetivo era aumentar o VO2 máx, o quanto de oxigênio o seu corpo usa em esforço forte. Para isso, conta o tempo que você passa em ritmo forte: foram 20:45 de tiros e 15:00 em Z4–Z5.\n\nO relógio deu 3,6 de efeito aeróbico, no nível melhora. Os 3 tiros de 200 m treinaram correr rápido com a perna já cansada da série."),
            Section(part: "compared", text: "Você fez 4 tiros a mais que 9 dias antes, em ritmo quase igual e com a FC 10 bpm mais baixa. Fazer mais com menos batimentos pode indicar que o seu corpo está gastando menos para correr nesse ritmo.\n\nO treino de 1 km fica só como referência: o formato é outro, e tiro mais longo costuma sair mais lento."),
            Section(part: "context", text: "Você chegou com a semana na média: 22,0 km nos 7 dias antes, contra 21,8 km por semana nas 4 anteriores. A prontidão era 72. O treino bom não veio de uma semana mais leve."),
            Section(part: "goal", text: "A sua meta é 10 km em 40:00, ou 4:00/km. Os tiros saíram 10 s/km mais rápidos que isso, com pausa entre eles. Velocidade para o ritmo da meta você mostrou. O que este treino não mostra é esse ritmo por mais tempo sem parar."),
            Section(part: "positive", text: "A regularidade. Sem o 1º tiro, os outros 11 de 400 m ficaram numa faixa de 5 s/km. Isso é controle de ritmo, e ajuda na prova."),
        ],
        steps: [
            NarrativePart(title: "Segure o 1º tiro dentro do alvo", text: "Você saiu a 3:46/km, e o ritmo caiu até o 7º. No começo do tiro, olhe o relógio e espere chegar a 3:50/km."),
            NarrativePart(title: "Mantenha a pausa de 1:00 até o fim", text: "A pausa de 1:30 depois do 4º não deixou o tiro seguinte mais rápido. A pausa curta faz parte do estímulo."),
        ],
        blocks: [
            Block(number: 1, texts: ["Os 3 km saíram a 5:00/km, com FC média de 140 bpm. As 4 acelerações de 100 m vieram no fim e deixaram a passada pronta para os tiros."]),
            Block(number: 2, texts: [
                "O 1º tiro saiu a 3:46/km, mais rápido que a ponta do alvo. Do 2º em diante você entrou na faixa e foi soltando aos poucos.",
                "Foi o trecho mais lento, com o 7º a 3:55/km. Mesmo assim, os 4 ficaram no alvo. O 8º, a 3:53/km, já mostrava a retomada.",
                "Você voltou à ponta rápida do alvo e fechou a 3:50/km, com FC média de 161 bpm no trecho.",
                "Quase todas saíram como previsto, em 1:00. A do 4º tiro durou 1:30 e não acelerou o tiro seguinte, que saiu a 3:54/km.",
            ]),
            Block(number: 3, texts: ["Cada tiro saiu mais rápido que o anterior: 3:42, 3:41 e 3:40/km. Acelerar depois da série de 400 m indica que o treino não passou do ponto.", "Foram de 1:00, sem mudança entre os tiros."]),
        ]
    )

    private static let threshold = DetailedNarrativeReply(
        sections: [
            Section(part: "summary", text: "Você segurou o mesmo ritmo nos 4 tiros de 2 km, todos no alvo. Foram 8,0 km fortes a 4:08/km, mais rápido e com a FC mais baixa que nos treinos parecidos."),
            Section(part: "workout", text: "Os 4 tiros saíram entre 4:07 e 4:09/km, uma diferença de só 2 s/km. O ritmo não caiu da primeira para a segunda metade da série, com 4:08/km nas duas.\n\nEm limiar, essa regularidade vale mais que um tiro muito rápido, porque mostra que você saiu num ritmo que dava para manter."),
            Section(part: "heartRate", text: "A FC foi subindo de tiro em tiro: 160 bpm no 1º, 163 no 2º, 166 no 3º e 169 no 4º. O ritmo ficou igual, então cada tiro custou um pouco mais que o anterior.\n\nNas recuperações ela caiu 29 bpm em média, e isso ajudou você a começar cada tiro no ritmo certo."),
            Section(part: "worked", text: "O objetivo era subir o seu limiar, o ritmo forte que você consegue segurar por cerca de 15 km. Foram 33:04 somados nos tiros e 32:00 em Z4–Z5, ou seja, quase todo o trecho forte ficou no esforço que o treino pedia.\n\nO relógio deu 3,4 de efeito aeróbico, no nível melhora."),
            Section(part: "compared", text: "Você fez 1 tiro a mais que 7 dias antes, 5 s/km mais rápido e com a FC 5 bpm mais baixa. As três mudanças foram para o lado bom ao mesmo tempo, e isso pode indicar que o seu corpo está gastando menos para correr nesse ritmo."),
            Section(part: "context", text: "A semana estava um pouco mais carregada: 31,0 km nos 7 dias antes, contra 28,8 km por semana nas 4 anteriores. Mesmo com 8% a mais de km, o ritmo saiu regular. A prontidão era 72."),
            Section(part: "goal", text: "A sua meta é 10 km em 40:00, ou 4:00/km. Os tiros saíram 8 s/km mais lentos que isso. Limiar treina segurar um ritmo forte por mais tempo, então este treino sozinho não diz se a meta está perto ou longe."),
            Section(part: "positive", text: "O controle do ritmo. A diferença entre o tiro mais rápido e o mais lento foi de 2 s/km, e isso ajuda na prova, quando sair forte demais custa caro."),
        ],
        steps: [NarrativePart(title: "Saia de novo no ritmo do 1º tiro", text: "Você abriu a 4:09/km e segurou a série inteira. Comece no meio do alvo e confira o relógio antes de acelerar.")],
        blocks: [
            Block(number: 1, texts: ["Você rodou 2 km a 5:20/km, com FC média de 134 bpm. Foi um começo leve, que deixou a parte forte para os tiros."]),
            Block(number: 2, texts: [
                "O 1º saiu a 4:09/km e o 2º, a 4:07/km. Os outros 2 ficaram a 4:08/km, bem no meio do alvo.", "Ela subiu de 160 bpm no 1º tiro para 169 no 4º, sem o ritmo mudar. O fim da série custou mais que o começo.",
                "As 3 foram de 2:00, como previsto.",
            ]),
            Block(number: 3, texts: ["Você soltou por 1 km a 5:30/km, com FC média de 138 bpm."]),
        ]
    )

    private static let long = DetailedNarrativeReply(
        sections: [
            Section(part: "summary", text: "Foi o seu longão mais comprido dos últimos 90 dias, e você correu a segunda metade um pouco mais rápido que a primeira. O único km fora do padrão foi o 15, por causa da subida de 30 m."),
            Section(part: "workout", text: "Você começou solto, a 5:00/km, e foi encontrando o ritmo até o km 5, a 4:50/km. Dali ao km 14 quase não houve mudança. A primeira metade saiu a 4:53/km e a segunda, a 4:50/km.\n\nO km 15 subiu 30 m e saiu a 5:10/km. Você voltou a 4:45/km logo depois, então a subida mudou o ritmo daquele km, não do treino."),
            Section(part: "heartRate", text: "A FC média foi de 139 bpm nos 5 primeiros km e de 149 nos 5 últimos. Para o mesmo ritmo, ela subiu 4%, uma mudança comum quando se corre por mais de 1 h.\n\nIsso mostra que o fim custou um pouco mais que o começo, sem você precisar baixar o ritmo."),
            Section(part: "worked", text: "O objetivo era aumentar a sua resistência, para você aguentar mais tempo correndo. O que conta aqui é o tempo em movimento: 1:17:45, com só 1:00 em Z4–Z5.\n\nO relógio deu 3,9 de efeito aeróbico, no nível melhora, mesmo com o esforço quase todo controlado."),
            Section(part: "compared", text: "Você foi mais longe que nos 3 longões parecidos, 6 s/km mais rápido que a média deles e com a FC 4 bpm mais baixa. Correr mais, mais rápido e com menos batimentos pode indicar que a sua resistência está melhorando."),
            Section(part: "context", text: "A semana estava perto da média: 36,0 km nos 7 dias antes, contra 35,0 km por semana nas 4 anteriores. A prontidão era 72, e a temperatura, de 25 °C. Nada disso aponta para um dia mais fácil que o normal."),
            Section(part: "goal", text: "A sua meta é 10 km em 40:00, ou 4:00/km. O longão saiu 52 s/km mais lento que isso, e esse é o esperado: ele treina correr por mais tempo, não o ritmo da prova."),
            Section(part: "positive", text: "Você correu os 16,0 km sem parar e ainda ganhou ritmo na segunda metade. Terminar assim mostra que o começo foi na medida."),
        ],
        steps: [NarrativePart(title: "Na subida, deixe o ritmo cair", text: "O km 15 subiu 30 m, e a FC média chegou a 152 bpm. Segure o esforço em vez do ritmo e volte ao normal depois do topo.")]
    )

    private static let easy = DetailedNarrativeReply(
        sections: [
            Section(part: "summary", text: "Você fez a rodagem leve do começo ao fim, a 5:30/km, sem passar por Z4–Z5. O ritmo ficou perto do que você faz nos treinos parecidos, com a FC 4 bpm mais baixa."),
            Section(part: "workout", text: "Tirando o km 1, a 5:35/km, todos os km ficaram entre 5:28 e 5:32/km. As duas metades saíram quase iguais, a 5:31 e 5:30/km. Você achou um ritmo confortável cedo e não precisou mexer nele."),
            Section(part: "heartRate", text: "A FC média foi de 132 bpm nos 3 primeiros km e de 138 nos 3 últimos. Para o mesmo ritmo, ela subiu 2%, muito pouco. O esforço do fim foi quase o mesmo do começo, que é o que se espera de um treino leve."),
            Section(part: "worked", text: "O objetivo era somar km e recuperar entre os treinos fortes. Foram 55:03 correndo e 0:00 em Z4–Z5, então o treino ficou no esforço certo para isso.\n\nO relógio deu 2,4 de efeito aeróbico, no nível manutenção. Numa rodagem, isso é bom: ela mantém o que você tem sem cansar para o próximo treino forte."),
            Section(part: "compared", text: "O ritmo ficou 3 s/km mais rápido que a média dos 8 treinos parecidos, uma diferença pequena, com a FC 4 bpm mais baixa. Menos batimentos num ritmo quase igual pode indicar que correr leve está custando menos para você."),
            Section(part: "context", text: "Você vinha de 30,0 km nos 7 dias antes, 5% acima da média das 4 semanas anteriores, de 28,5 km. A prontidão era 72. É uma semana normal, em que uma rodagem leve ajuda a somar km sem pesar."),
            Section(part: "goal", text: "A sua meta é 10 km em 40:00, ou 4:00/km. Esta rodagem saiu 90 s/km mais lenta que isso, e é assim que deve ser. Treino leve não mostra se a meta está perto ou longe."),
            Section(part: "positive", text: "Você resistiu a acelerar. Do km 2 ao km 10 o ritmo quase não mudou, e isso deixa as pernas inteiras para o próximo treino forte."),
        ],
        steps: [NarrativePart(title: "Comece como hoje, mais solto", text: "O km 1 saiu a 5:35/km, e o ritmo veio sozinho depois. Deixe o corpo aquecer antes de olhar o relógio.")]
    )
}
