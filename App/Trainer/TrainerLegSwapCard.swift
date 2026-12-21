import SwiftUI

struct TrainerLegSwapCard: View {
    let swap: TrainerLegSwap
    let onSwap: () -> Void
    let onKeep: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSStatusLine(tone: .attention, title: TrainerMFITText.swapHeadline(swap), text: TrainerMFITText.swapBody(swap))
            VStack(spacing: DSSpacing.s1) {
                Button(TrainerMFITConstants.swapButton, action: onSwap).buttonStyle(.ds(.secondary))
                Button(TrainerMFITConstants.keepButton, action: onKeep).buttonStyle(.ds(.text)).frame(maxWidth: .infinity)
            }
        }
        .brandCard()
    }
}
