enum MoreNoticeText {
    static let timesSection = "Horários"
    static let minimumTime = "Prontidão, não antes de"
    static let eveTime = "Avisos da véspera"
    static let timesFooter = "Véspera: calor no longão e treino ainda não enviado ao relógio."
    static let silenceSection = "Silêncio noturno"
    static let silenceToggle = "Sem avisos à noite"
    static let silenceFrom = "De"
    static let silenceUntil = "Até"
    static let silenceFooter = "Aviso que cair no silêncio espera o fim dele. Treino finalizado, força ao vivo, prova e avisos da véspera não esperam."
    static let workoutDayFooter = "O iOS decide quando o app acorda, então em alguns dias o aviso de manhã não sai."

    static func weeklyEmailDetail(weekday: Int) -> String {
        "\(WeeklyPublishText.onAnchorDay(weekday)): a semana fechada e a próxima."
    }
    static let planEmailToggle = "E-mail a cada mudança no plano"
    static let planEmailDetail = "Antes e depois de cada treino alterado, com o motivo."
    static let accountEmails = "E-mails da conta"
    static let accountEmailsDetail = "Confirmação de e-mail, troca de senha e convites sempre chegam. Não dá para desligar."

    static func groupTitle(_ group: NoticeGroup) -> String {
        switch group {
        case .workoutDay: "Treino do dia"
        case .plan: "Plano"
        case .account: "Conta e app"
        }
    }

    static func title(_ kind: NoticeKind) -> String {
        switch kind {
        case .morning: "Prontidão de manhã"
        case .missingNight: "A noite não chegou"
        case .longHeat: "Calor no longão de amanhã"
        case .workoutFinish: "Treino terminado"
        case .watchPending: "Treino não chegou ao relógio"
        case .strengthLive: "Força começou no relógio"
        case .planSignals: "Plano atualizado"
        case .planChanges: "Mudanças no plano"
        case .weekOnWatch: "Semana no relógio"
        case .claudeWorkouts: "Treinos do Claude prontos"
        case .mfitChange: "Treino novo no MFIT"
        case .strengthPlanEnd: "Fim do plano de força"
        case .strengthRecord: "Recorde de força"
        case .planBadges: "Selos do bloco"
        case .races: "Avisos de prova"
        case .connection: "Conexão caiu"
        case .stravaRuns: "Corridas sem o relógio"
        case .appVersion: "Versão nova"
        case .loopApp: "App novo"
        case .installExpiry: "Validade da instalação"
        }
    }

    static func detail(_ kind: NoticeKind) -> String {
        switch kind {
        case .morning: "Avisa a prontidão do dia quando o HRV e o sono da noite chegam, nunca antes do horário mínimo."
        case .missingNight: "O relógio ainda não mandou HRV e sono, por isso a prontidão não saiu."
        case .longHeat: "Temperatura e orvalho no seu horário, quanto o pace sobe e um horário melhor."
        case .workoutFinish: "Nota e ponto principal da análise. Precisa da integração do Garmin Connect com o Apple Saúde."
        case .watchPending: "“Limiar de amanhã não está no Garmin”, com o botão Enviar ao Garmin."
        case .strengthLive: "Treino de força aberto no relógio com o app fechado, para acompanhar no iPhone."
        case .planSignals: "Os sinais de recuperação anteciparam ou aliviaram a semana."
        case .planChanges: "Treino de hoje mudou, Treino de amanhã mudou."
        case .weekOnWatch: "Semana publicada no relógio e como fechou a anterior."
        case .claudeWorkouts: "Prontos para revisar e aplicar no Treinador."
        case .mfitChange: "O professor mudou ou criou um treino."
        case .strengthPlanEnd: "Plano de força terminou, com quantos treinos foram feitos."
        case .strengthRecord: "Recorde de carga num exercício."
        case .planBadges: "Selo novo em Evolução › Conquistas."
        case .races: "Na véspera: largada, hora de dormir e kit. Na manhã: pace, água e prontidão."
        case .connection: "Garmin desconectado ou Strava desconectado."
        case .stravaRuns: "Corrida no Strava sem o relógio, com Importar e Ignorar."
        case .appVersion: "Versão nova instalada, com as novidades, ou disponível para instalar pelo Mac."
        case .loopApp: "Uma vez, às 8h, quando o loop estiver disponível para baixar."
        case .installExpiry: "O app para de abrir amanhã. Deixe o aparelho perto do Mac."
        }
    }
}
