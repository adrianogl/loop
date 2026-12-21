import Testing
@testable import loop

@Suite struct AccountEntryTextTests {
    @Test func userMistakesAreBadAndWaitingIsAttention() {
        #expect(AccountEntryText.tone(for: AccountConstants.invalidCredentials) == .bad)
        #expect(AccountEntryText.tone(for: AccountConstants.mismatch) == .bad)
        #expect(AccountEntryText.tone(for: AccountConstants.emailTaken) == .bad)
        #expect(AccountEntryText.tone(for: AccountConstants.offline) == .attention)
        #expect(AccountEntryText.tone(for: AccountConstants.rateLimited) == .attention)
    }

    @Test func statusPrefersTheErrorOverTheNotice() {
        let failed = AccountEntryText.status(error: AccountConstants.invalidCredentials, notice: "Enviado")
        #expect(failed?.tone == .bad)
        #expect(failed?.text == AccountConstants.invalidCredentials)
        #expect(AccountEntryText.status(error: AccountConstants.offline)?.tone == .attention)
        let sent = AccountEntryText.status(error: nil, notice: "Enviado")
        #expect(sent?.tone == .good)
        #expect(sent?.text == "Enviado")
        #expect(AccountEntryText.status(error: nil) == nil)
    }

    @Test func identityErrorsGoBackToTheFirstStep() {
        #expect(AccountEntryText.identityMessages.contains(AccountConstants.inviteRequired))
        #expect(AccountEntryText.identityMessages.contains(AccountConstants.emailTaken))
        #expect(!AccountEntryText.identityMessages.contains(AccountConstants.shortPassword))
    }

    @Test func emailShapeIsCheckedBeforeTheSecondStep() {
        #expect(AccountEntryText.isEmailShaped("atleta@exemplo.com"))
        #expect(AccountEntryText.isEmailShaped(" atleta@exemplo.com.br "))
        #expect(!AccountEntryText.isEmailShaped("atleta"))
        #expect(!AccountEntryText.isEmailShaped("@exemplo.com"))
        #expect(!AccountEntryText.isEmailShaped("atleta@exemplo"))
        #expect(!AccountEntryText.isEmailShaped("atleta@exemplo."))
    }

    @Test func stepAndInviteSentences() {
        #expect(AccountEntryText.step(.identity) == "1 de 2")
        #expect(AccountEntryText.step(.password) == "2 de 2")
        #expect(AccountEntryText.invite(from: "Marina") == "Marina te convidou.")
        #expect(AccountEntryText.invite(from: nil) == AccountEntryConstants.inviteFallback)
    }
}
