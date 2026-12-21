import RemoteSync
import SwiftUI
import UIKit

struct InviteDeliverySheet: View {
    let delivery: InviteDelivery
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private typealias C = InvitesConstants

    var body: some View {
        NavigationStack {
            TrainerPlanPageFrame(title: C.shareTitle) {
                if let code = delivery.installCode {
                    Text(C.installCodeLabel).font(.caption).foregroundStyle(BrandColors.dim)
                    Text(code).font(BrandFonts.number(C.codeSize)).foregroundStyle(BrandColors.text).textSelection(.enabled)
                    Text(C.installCodeHint).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                if delivery.mailed, let email = delivery.invite.email {
                    DSLaneGroup {
                        DSLane(title: String(format: C.mailedFormat, email))
                    }
                } else {
                    DSLaneGroup(title: C.messageTitle) {
                        DSQuote(text: delivery.message).padding(.vertical, DSSpacing.s3)
                    }
                    Text(C.shareText).font(.footnote).foregroundStyle(BrandColors.dim)
                    ShareLink(item: delivery.message) { Label(C.share, systemImage: C.shareSymbol) }
                        .buttonStyle(.ds(.primary))
                    Button(copied ? C.copied : C.copy) {
                        UIPasteboard.general.string = delivery.message
                        copied = true
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(copied ? BrandColors.dim : BrandColors.accent)
                    .buttonStyle(.plain)
                    .frame(minHeight: DSLaneConstants.minHeight)
                }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(C.done) { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
