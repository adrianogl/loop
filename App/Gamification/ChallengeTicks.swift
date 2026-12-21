import Insights
import SwiftUI

struct ChallengeTickLanes: View {
    let challenge: PhaseChallenge

    var body: some View {
        ForEach(challenge.ticks) { tick in
            DSLane(title: TrainerText.weekdayShort(tick.day).capitalized) {
                Text(GamificationText.tickValue(tick))
                    .font(BrandFonts.number(DSLaneConstants.valueSize))
                    .foregroundStyle(color(tick.state))
            }
        }
    }

    private func color(_ state: PhaseChallengeTickState) -> Color {
        switch state {
        case .done: BrandColors.ready
        case .failed: BrandColors.danger
        case .pending: BrandColors.dim
        }
    }
}
