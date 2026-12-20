import Insights
import SwiftUI

struct ChallengeTicks: View {
    let challenge: PhaseChallenge

    private typealias C = GamificationConstants

    var body: some View {
        HStack(spacing: C.tickSpacing) {
            ForEach(challenge.ticks) { tick in
                Text(GamificationText.tick(tick, kind: challenge.kind))
                    .font(.caption.weight(tick.state == .done ? .bold : .regular))
                    .foregroundStyle(color(tick.state))
                    .frame(maxWidth: .infinity, minHeight: C.tickHeight)
                    .background(fill(tick.state), in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
            }
        }
    }

    private func color(_ state: PhaseChallengeTickState) -> Color {
        switch state {
        case .done: BrandColors.accent
        case .failed: BrandColors.attentionText
        case .pending: BrandColors.dim
        }
    }

    private func fill(_ state: PhaseChallengeTickState) -> Color {
        switch state {
        case .done: BrandColors.accentFill.opacity(C.tickFillOpacity)
        case .failed: BrandColors.attention.opacity(C.tickFillOpacity)
        case .pending: BrandColors.track
        }
    }
}
