import Foundation
import os

enum AccountConstants {
    static let keepAccount = "Manter a conta"
    static let deleteConfirmation = DSConfirmContent(title: deleteConfirmTitle, subtitle: deleteConfirmText, confirmTitle: deleteAccount, keepTitle: keepAccount, style: .destructive)

    static let logger = Logger(subsystem: "loop", category: "Account")
    static let keychainAccount = "account-session"
    static let userDefaultsKey = "accountUser"
    static let passwordMinLength = 10
    static let fieldHeight: Double = 50
    static let buttonHeight: Double = 52
    static let formMaxWidth: Double = 420

    static let nameLabel = "Nome"
    static let emailLabel = "E-mail"
    static let passwordLabel = "Senha"
    static let currentPasswordLabel = "Senha atual"
    static let newPasswordLabel = "Nova senha"
    static let confirmNewLabel = "Confirmar nova senha"
    static let newPasswordHint = "Mínimo de 10 caracteres, diferente da atual."
    static let enter = "Entrar"
    static let create = "Criar conta"
    static let sendLink = "Enviar link"
    static let forgotLink = "Esqueci a senha"
    static let noAccount = "Ainda não tem conta?"
    static let haveAccount = "Já tem conta?"
    static let backToLogin = "Voltar para o login"
    static let accountTitle = "Conta"
    static let changePasswordTitle = "Alterar senha"
    static let endOthers = "Encerrar outras sessões"
    static let savePassword = "Salvar nova senha"
    static let passwordChanged = "Senha alterada."
    static let profileSection = "Dados"
    static let securitySection = "Segurança"
    static let exitSection = "Saída"
    static let verified = "confirmado"
    static let activeSession = "sessão ativa"
    static let thisDevice = "Este aparelho"
    static let endSession = "Encerrar"
    static let signOut = "Sair"
    static let deleteAccount = "Apagar conta"
    static let deleteConfirmTitle = "Apagar a conta?"
    static let deleteConfirmText = "Apaga a conta e tudo o que está nela: provas, metas, plano do treinador, conversas, preferências, força, credenciais e o token do relógio. Também apaga os dados deste aparelho. Não dá para desfazer."
    static let deleteNote = "Apagar a conta remove do servidor e deste aparelho tudo o que você cadastrou no loop. Os dados no Garmin, no MFIT e no Strava continuam lá. Não dá para desfazer."
    static let unverified = "E-mail não confirmado."
    static let resend = "Reenviar confirmação"
    static let resent = "Enviamos o link de novo."

    static func seen(_ date: Date) -> String { "visto em " + date.formatted(date: .abbreviated, time: .shortened) }

    static let mismatch = "As senhas não são iguais."
    static let shortPassword = "A senha precisa de pelo menos 10 caracteres."
    static let invalidCredentials = "E-mail ou senha incorretos."
    static let emailTaken = "Já existe uma conta com esse e-mail. Entre com ela."
    static let legacyUnavailable = "A chave de sync deste aparelho já está numa conta. Entre com o e-mail dela."
    static let invalidEmail = "Confira o e-mail."
    static let invalidName = "Informe seu nome."
    static let rateLimited = "Muitas tentativas. Espere alguns minutos."
    static let mailUnavailable = "O envio de e-mail não está disponível agora."
    static let wrongCurrent = "A senha atual não confere."
    static let offline = "Não conectou ao servidor. Confira a internet."
    static let generic = "Não deu certo. Tente de novo."
    static let inviteRequired = "O cadastro é só por convite. Peça um convite a quem te indicou o loop."
    static let invalidInvite = "Este convite venceu ou já foi usado. Peça um novo a quem te convidou."

    static let linkInviteHost = "convite"
    static let linkVerifyHost = "confirmar"
    static let linkResetHost = "redefinir-senha"
    static let linkInviteQuery = "c"
    static let linkTokenQuery = "token"

    static let inviteSignedInText = "Este aparelho já está numa conta do loop. Para usar o convite, saia da conta em Mais › Conta e abra o link de novo."
    static let passwordReset = "Senha alterada. Entre com a nova senha."
    static let expiredText = "O link vale por 24 horas. Peça outro em Mais › Conta."
    static let continueLabel = "Continuar"
    static let close = "Fechar"
}
