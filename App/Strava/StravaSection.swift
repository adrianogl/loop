import SwiftUI

struct StravaSection: View {
    let model: StravaModel
    @State private var confirmsDisconnect = false

    private typealias C = StravaConstants

    var body: some View {
        DSLaneGroup(title: C.accountGroup, first: true) {
            DSLane(title: C.stateRow, detail: model.status.connected && !model.status.athleteName.isEmpty ? model.status.athleteName : nil) {
                DSStateBadge(tone: model.status.connected ? .good : .neutral, text: model.status.connected ? MoreText.badgeConnected : MoreText.badgeDisconnected)
            }
        }
        .toolbar {
            if model.status.connected {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(C.disconnect, role: .destructive) { confirmsDisconnect = true }
                    } label: {
                        Image(systemName: TrainerPlanScreenConstants.menuSymbol)
                    }
                    .disabled(model.phase == .working)
                }
            }
        }
        .confirmationDialog(C.disconnectTitle, isPresented: $confirmsDisconnect, titleVisibility: .visible) {
            Button(C.disconnect, role: .destructive) { Task { await model.disconnect() } }
            Button(C.cancel, role: .cancel) {}
        } message: {
            Text(C.disconnectMessage)
        }
        if model.status.connected {
            DSLaneGroup(title: C.summaryGroup) {
                DSLaneToggle(title: C.toggleTitle, isOn: Binding(
                    get: { model.status.enabled },
                    set: { value in Task { await model.setEnabled(value) } }
                ))
                DSLane(title: C.formatTitle, value: C.formatName, color: BrandColors.dim, style: .text)
                DSQuote(text: C.example).padding(.vertical, DSSpacing.s3)
            }
            Text(C.exampleTitle).font(.caption).foregroundStyle(BrandColors.dim)
            DSLaneGroup(title: C.importGroup) {
                NavigationLink { StravaImportView(model: model) } label: {
                    DSLane(title: StravaImportText.title, showsChevron: true)
                }
                .buttonStyle(.plain)
            }
        } else {
            Text(C.connectIntro).font(.subheadline).foregroundStyle(BrandColors.text)
            Button(model.phase == .working ? C.connecting : C.connect) { Task { await model.connect() } }
                .buttonStyle(.ds(.primary))
                .disabled(model.phase == .working)
        }
        if let message = model.message {
            DSStatusLine(tone: .bad, text: message)
        }
        Text(C.footer).font(.footnote).foregroundStyle(BrandColors.dim)
    }
}
