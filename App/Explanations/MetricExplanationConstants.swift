import Insights

enum MetricExplanationConstants {
    static let what = "O que é"
    static let improves = "O que melhora na corrida"
    static let use = "Para que serve"

    static let items: [MetricKind: [DSExplanationItem]] = [
        .thresholdPace: [
            DSExplanationItem(title: what, text: "O pace que você sustenta nos blocos dos treinos de limiar, um esforço forte e controlado."),
            DSExplanationItem(title: improves, text: "Quanto mais rápido, maior o ritmo que você aguenta por muito tempo. É um dos três fatores que mais explicam o resultado em provas longas."),
        ],
        .zone2Pace: [
            DSExplanationItem(title: what, text: "O pace das suas corridas enquanto a FC está na Z2, sem o aquecimento."),
            DSExplanationItem(title: improves, text: "Mais rápido com a mesma FC quer dizer que o ritmo leve custa menos esforço. Calor, subida e cansaço também mexem nele."),
        ],
        .vo2max: [
            DSExplanationItem(title: what, text: "O máximo de oxigênio que o corpo consegue usar por minuto, para cada quilo. É uma estimativa do relógio."),
            DSExplanationItem(title: improves, text: "É o teto do seu esforço aeróbico. Junto com o limiar e a economia de corrida, explica boa parte do resultado em provas longas."),
        ],
        .cadence: [
            DSExplanationItem(title: what, text: "Quantos passos você dá por minuto, contando os dois pés. O descanso parado entre blocos puxa o número para baixo."),
            DSExplanationItem(title: improves, text: "Passos um pouco mais curtos e frequentes aliviam o joelho e o quadril. No gasto de energia, o efeito é pequeno."),
        ],
        .groundContact: [
            DSExplanationItem(title: what, text: "Quanto tempo cada pé fica no chão a cada passo."),
            DSExplanationItem(title: use, text: "Sozinho, não indica melhora: os estudos não acharam ligação com o gasto de energia. Serve para notar mudança no seu jeito de correr."),
        ],
        .verticalOscillation: [
            DSExplanationItem(title: what, text: "Quanto o corpo sobe e desce a cada passo."),
            DSExplanationItem(title: improves, text: "Subir e descer menos costuma vir junto com menor gasto de energia no mesmo ritmo."),
        ],
        .hillStrength: [
            DSExplanationItem(title: what, text: "Seu ritmo nas subidas, corrigido pela inclinação, contra o ritmo no plano com FC parecida. 100 é igual ao plano."),
            DSExplanationItem(title: improves, text: "Acima de 100, você sobe bem para o ritmo que tem no plano. Treino em subida pode melhorar a economia de corrida e o tempo de 5 km."),
        ],
        .durability: [
            DSExplanationItem(title: what, text: "Quanto o ritmo cai em relação à FC da primeira para a segunda metade das corridas contínuas longas."),
            DSExplanationItem(title: improves, text: "Perto de zero, você termina tão inteiro quanto começou. Na maratona, quem cai menos corre melhor. Calor aumenta o número."),
        ],
        .fitness: [
            DSExplanationItem(title: what, text: "A carga média dos seus treinos nas últimas semanas, com mais peso para os recentes."),
            DSExplanationItem(title: improves, text: "Subindo, você está sustentando mais treino. Não mede velocidade: pode subir sem você ficar mais rápido."),
        ],
        .monthlyVolume: [
            DSExplanationItem(title: what, text: "Os km corridos nos últimos 30 dias, somados a cada dia."),
            DSExplanationItem(title: improves, text: "É a base para as provas longas. Mais volume em ritmo leve costuma aparecer junto de resultados melhores."),
        ],
        .loadFocus: [
            DSExplanationItem(title: what, text: "Quanto da carga das últimas 4 semanas veio do tempo em Z1 e Z2."),
            DSExplanationItem(title: use, text: "Mostra se há treino leve suficiente para sustentar os fortes. Corredores de alto nível passam a maior parte do tempo em ritmo leve."),
        ],
        .zoneDistribution: [
            DSExplanationItem(title: what, text: "Quanto do seu tempo de corrida nas últimas 4 semanas foi em Z1 e Z2."),
            DSExplanationItem(title: use, text: "Mostra se há treino leve suficiente para sustentar os fortes. Corredores de alto nível passam a maior parte do tempo em ritmo leve."),
        ],
        .restingHeartRate: [
            DSExplanationItem(title: what, text: "Seus batimentos por minuto em repouso, medidos pelo relógio."),
            DSExplanationItem(title: use, text: "Compare com o seu normal, não com o de outra pessoa. Vários dias acima dele podem ser cansaço, pouco sono, calor ou doença."),
        ],
        .hrv: [
            DSExplanationItem(title: what, text: "Quanto varia o tempo entre um batimento e outro durante a noite."),
            DSExplanationItem(title: use, text: "Mostra como você está se recuperando. Um dia só varia muito: olhe a média da semana contra o seu normal."),
        ],
        .sleep: [
            DSExplanationItem(title: what, text: "A nota do relógio para a sua noite, de 0 a 100."),
            DSExplanationItem(title: use, text: "Uma noite sem dormir derruba o desempenho. Uma noite curta tem efeito menos claro, então olhe a semana."),
        ],
        .bodyBattery: [
            DSExplanationItem(title: what, text: "Uma estimativa da Garmin da sua energia ao acordar, de 0 a 100."),
            DSExplanationItem(title: use, text: "Ajuda a escolher o dia do treino forte. Entra na prontidão com HRV, sono e carga."),
        ],
        .thresholdHeartRate: [
            DSExplanationItem(title: what, text: "Seus batimentos por minuto no ritmo de limiar, um esforço forte que ainda dá para sustentar."),
            DSExplanationItem(title: use, text: "É a base das suas zonas de FC. Quando ela muda, as zonas mudam junto."),
        ],
    ]
}
