import SwiftUI

struct NoticeGarminRow: View {

    let pending: Int
    let sending: Bool
    let onSend: () -> Void

    var body: some View {
        DSLane(title: NoticeInboxText.garmin, detail: pending > 0 ? nil : NoticeInboxText.garminCurrent) {
            HStack(spacing: DSSpacing.s3) {
                if pending > 0 {
                    Text(DSStateTone.attention.mark + DSStateBadgeConstants.separator + NoticeInboxText.garminPending(pending))
                        .font(.caption)
                        .foregroundStyle(BrandColors.attentionText)
                        .multilineTextAlignment(.trailing)
                    Button(NoticeInboxText.garminSend, action: onSend)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandColors.accent)
                        .buttonStyle(.plain)
                        .frame(minHeight: DSLaneConstants.minHeight)
                        .disabled(sending)
                }
            }
        }
    }
}
