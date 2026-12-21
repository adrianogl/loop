import Insights
import SwiftUI

struct RaceCandidatesCard: View {
    let candidates: [RaceCandidate]
    let onConfirm: (Int64) -> Void
    let onDecline: (Int64) -> Void

    var body: some View {
        DSLane(title: RacesConstants.candidatesTitle, value: "\(candidates.count)", color: BrandColors.attentionText)
        ForEach(candidates) { candidate in
            RaceDecisionLane(
                title: candidate.name, detail: RacesText.candidateDetail(candidate),
                primary: RacesConstants.confirmCandidate, onPrimary: { onConfirm(candidate.activityId) },
                secondary: RacesConstants.declineCandidate, onSecondary: { onDecline(candidate.activityId) }
            )
        }
    }
}
