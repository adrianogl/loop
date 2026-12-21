import SwiftUI
import UIKit

struct ClaudeSettingsSection: View {
    let model: RemoteSyncModel
    @State private var token: String?
    @State private var copied: String?

    var body: some View {
        Text(ClaudeText.settingsIntro).font(.subheadline).foregroundStyle(BrandColors.text)
        if model.status == .off {
            DSStatusLine(tone: .attention, text: ClaudeText.needsSync)
        }
        DSLaneGroup(title: ClaudeText.tokenGroup) {
            DSLane(title: ClaudeText.stateRow, detail: model.mcpTokenCreatedAt.map(ClaudeText.since)) {
                DSStateBadge(tone: model.mcpTokenCreatedAt == nil ? .neutral : .good, text: model.mcpTokenCreatedAt == nil ? ClaudeText.noTokenBadge : ClaudeText.activeBadge)
            }
        }
        .toolbar {
            if model.mcpTokenCreatedAt != nil {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(ClaudeText.regenerateToken) { Task { token = await model.generateMcpToken() } }
                            .disabled(model.status == .off)
                        Button(ClaudeText.revokeToken, role: .destructive) {
                            Task {
                                await model.revokeMcpToken()
                                token = nil
                            }
                        }
                    } label: {
                        Image(systemName: TrainerPlanScreenConstants.menuSymbol)
                    }
                    .disabled(model.isWorking)
                }
            }
        }
        if let token {
            snippet(ClaudeText.codeTitle, ClaudeText.codeCommand(token: token), button: ClaudeText.copyCommand)
            snippet(ClaudeText.desktopTitle, ClaudeText.desktopConfig(token: token), button: ClaudeText.copyConfig)
            DSStatusLine(tone: .attention, text: ClaudeText.tokenOnce)
        }
        if model.mcpTokenCreatedAt == nil {
            Button(ClaudeText.generateToken) { Task { token = await model.generateMcpToken() } }
                .buttonStyle(.ds(.primary))
                .disabled(model.isWorking || model.status == .off)
        }
        if let error = model.mcpError {
            DSStatusLine(tone: .bad, text: error)
        }
    }

    private func snippet(_ title: String, _ text: String, button: String) -> some View {
        DSLaneGroup(title: title) {
            VStack(alignment: .leading, spacing: 0) {
                DSQuote(text: text, monospaced: true).padding(.top, DSSpacing.s3)
                Button(copied == title ? ClaudeText.copiedShort : button) {
                    UIPasteboard.general.string = text
                    copied = title
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(copied == title ? BrandColors.dim : BrandColors.accent)
                .buttonStyle(.plain)
                .frame(minHeight: DSLaneConstants.minHeight)
            }
        }
    }
}
