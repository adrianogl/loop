import Foundation
import GarminAPI
import RemoteSync
import SwiftUI
import Testing
@testable import loop

private final class SilentTransport: HTTPTransport {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        (Data(), HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!)
    }
}

@MainActor
@Suite struct AccountEntrySnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private func account() -> AccountModel {
        AccountModel(store: MemoryKeyStore(), transport: SilentTransport(), baseURL: URL(string: "https://sync.example.test")!, defaults: UserDefaults(suiteName: "entry-\(UUID().uuidString)")!, device: "iPhone")
    }

    private func render(_ name: String, @ViewBuilder content: () -> some View) throws {
        for scheme in [ColorScheme.dark, .light] {
            let view = VStack(alignment: .leading, spacing: AccountEntryConstants.sectionSpacing) { content() }
                .padding(.horizontal, AccountEntryConstants.horizontalPadding)
                .padding(.vertical, 24)
                .frame(width: 390, alignment: .topLeading)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let data = try #require(renderer.uiImage?.pngData())
            #expect(!data.isEmpty)
            if let output = Self.output {
                try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
                try data.write(to: output.appending(path: "entrada-\(name)-\(scheme == .dark ? "escuro" : "claro").png"))
            }
        }
    }

    @Test func rendersEntryScreens() throws {
        let model = account()
        let preview = InvitePreview(name: "Atleta", email: "atleta@exemplo.com", inviterName: "Marina", expiresAt: Date(timeIntervalSince1970: 1_798_329_600))
        try render("entrar") { LoginView(model: model, screen: .constant(.login)) }
        try render("criar-1") { SignupView(model: model, screen: .constant(.signup)) }
        try render("criar-2") { SignupView(model: model, screen: .constant(.signup), step: .password) }
        try render("recuperar") { ForgotPasswordView(model: model, screen: .constant(.forgot)) }
        try render("recuperar-enviado") { ForgotPasswordView(model: model, screen: .constant(.forgot), sent: true) }
        try render("convite") { InviteSignupView(model: model, token: "t", close: {}, preview: preview, loaded: true) }
        try render("convite-abrindo") { InviteSignupView(model: model, token: "t", close: {}) }
        try render("convite-vencido") { InviteSignupView(model: model, token: "t", close: {}, loaded: true) }
        try render("confirmar") { VerifyEmailView(model: model, token: "t", close: {}, state: .verified) }
        try render("confirmar-expirado") { VerifyEmailView(model: model, token: "t", close: {}, state: .expired) }
        try render("nova-senha") { ResetPasswordView(model: model, token: "t", close: {}) }
        try render("relogio") {
            AccountEntryWordmark()
            DSAnswerHeadline(primary: WatchKindConstants.choiceTitle, secondary: WatchKindConstants.choiceText)
            WatchChoiceOption(kind: .garmin, isSelected: true) {}
            WatchChoiceOption(kind: .appleWatch, isSelected: false) {}
        }
        try render("primeiro-sync") { FirstSyncView() }
        try render("mensagens") {
            if let status = AccountEntryText.status(error: AccountConstants.invalidCredentials) {
                DSStatusLine(tone: status.tone, text: status.text)
            }
            if let status = AccountEntryText.status(error: AccountConstants.offline) {
                DSStatusLine(tone: status.tone, text: status.text)
            }
            if let status = AccountEntryText.status(error: nil, notice: AccountConstants.passwordReset) {
                DSStatusLine(tone: status.tone, text: status.text)
            }
        }
    }

    @Test func rendersConfirmations() throws {
        try render("conf-excluir") {
            DSConfirmSheetBody(content: ActivityExclusionConstants.ownConfirmation(subtitle: "Rodagem 12,0 km · sex., 18/12"), onKeep: {}, onConfirm: {})
        }
        try render("conf-forca") { DSConfirmSheetBody(content: StrengthPlanText.endConfirmation, onKeep: {}, onConfirm: {}) }
        try render("conf-desfazer") {
            DSUndoBar(item: DSUndoItem(text: TrainerPlanScreenText.lightWeekDone(index: 7, marking: true), undo: {})) {}
            ActivityDeleteFailureBar(text: ActivityExclusionConstants.garminFailed) {}
        }
    }
}
