enum ExplanationConstants {
    static let readinessTitle = "Prontidão"
    static let forecastTitle = "Previsão de prova"
    static let zonesTitle = "Zonas"
    static let runningFormTitle = "Forma de correr"

    static let readiness = [
        DSExplanationItem(title: "HRV", text: "Quanto varia o tempo entre os batimentos à noite. Mostra a recuperação."),
        DSExplanationItem(title: "Sono", text: "A nota do relógio para a noite."),
        DSExplanationItem(title: "Body Battery", text: "Estimativa da Garmin da sua energia ao acordar."),
        DSExplanationItem(title: "Carga", text: "O treino dos últimos dias contra o que você vem fazendo. O ideal fica entre 0,8 e 1,3."),
    ]

    static let forecast = [
        DSExplanationItem(title: "O que é", text: "O tempo que você faria hoje em cada distância, pelas provas e pelos últimos treinos de limiar e VO2."),
        DSExplanationItem(title: "O que melhora na corrida", text: "Mostra se o treino está virando resultado e se o alvo da prova está no seu alcance."),
    ]

    static let sameEffort = [
        DSExplanationItem(title: "O que é", text: "O ritmo que você corre com a mesma FC, no começo do período e agora. Se ele ficou mais rápido, você ganhou condicionamento."),
        DSExplanationItem(title: "Quando conta", text: "Só quando a diferença é maior que a variação normal de um treino para outro."),
        DSExplanationItem(title: "Fôlego no longão", text: "Quanto a FC sobe no fim do treino, no mesmo ritmo. Quanto menos sobe, mais tempo você sustenta o ritmo."),
    ]

    static let trainingLoad = [
        DSExplanationItem(title: "O que é", text: "Quanto o treino pesa, de 1 a 10. Junta o tempo de corrida e a zona de cada trecho."),
        DSExplanationItem(title: "Para que serve", text: "Para ver onde estão os dias pesados e deixar um dia leve perto deles."),
    ]

    static let zones = [
        DSExplanationItem(title: "O que é", text: "Faixas de FC calculadas pelo seu limiar."),
        DSExplanationItem(title: "O que cada uma melhora", text: "Z1 recupera. Z2 constrói a base sem cansar muito. Z3 treina o ritmo de maratona. Z4 aumenta o ritmo que você sustenta. Z5 aumenta o máximo de oxigênio que você usa."),
    ]

    static let trainingEffect = [
        DSExplanationItem(title: "Efeito aeróbico", text: "Nota da Garmin, de 0 a 5, do impacto no seu condicionamento. De 2 a 2,9 mantém, de 3 a 3,9 melhora e 5 é demais sem descanso depois."),
        DSExplanationItem(title: "Carga do relógio", text: "Quanto o treino exigiu, na conta da Garmin. Vale comparar com treinos seus do mesmo tipo."),
    ]

    static let runningForm = [
        DSExplanationItem(title: "Cadência", text: "Passos por minuto."),
        DSExplanationItem(title: "Passada", text: "A distância de cada passo."),
        DSExplanationItem(title: "Contato", text: "Quanto tempo o pé fica no chão."),
        DSExplanationItem(title: "Para que serve", text: "Compare com a média do treino. Mudança no fim, com o mesmo ritmo, pode ser cansaço."),
    ]
}
