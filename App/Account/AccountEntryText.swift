import Foundation

enum AccountEntryText {
    private typealias C = AccountConstants

    static let badMessages: Set<String> = [
        C.invalidCredentials, C.mismatch, C.shortPassword, C.emailTaken, C.legacyUnavailable,
        C.invalidEmail, C.invalidName, C.inviteRequired, C.wrongCurrent,
    ]

    static let identityMessages: Set<String> = [
        C.inviteRequired, C.emailTaken, C.invalidEmail, C.invalidName, C.legacyUnavailable,
    ]

    static func tone(for message: String) -> DSStateTone {
        badMessages.contains(message) ? .bad : .attention
    }

    static func status(error: String?, notice: String? = nil) -> (tone: DSStateTone, text: String)? {
        if let error { return (tone(for: error), error) }
        if let notice { return (.good, notice) }
        return nil
    }

    static func step(_ step: AccountSignupStep) -> String {
        String(format: AccountEntryConstants.stepFormat, step.rawValue + 1, AccountEntryConstants.signupSteps)
    }

    static func invite(from inviter: String?) -> String {
        guard let inviter, !inviter.isEmpty else { return AccountEntryConstants.inviteFallback }
        return String(format: AccountEntryConstants.inviteFromFormat, inviter)
    }

    static func isEmailShaped(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        guard let at = trimmed.firstIndex(of: "@"), at != trimmed.startIndex else { return false }
        let domain = trimmed[trimmed.index(after: at)...]
        guard let dot = domain.lastIndex(of: "."), dot != domain.startIndex else { return false }
        return domain.index(after: dot) != domain.endIndex
    }
}
