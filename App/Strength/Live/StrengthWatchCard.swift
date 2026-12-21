import Insights
import SwiftUI
import LoopCore

private typealias T = StrengthLiveText

struct StrengthWatchCard: View {
    let plan: LiveStrengthPlan
    let onResend: () -> Void

    var body: some View {
        let _ = StrengthLiveModel.shared.plansRevision
        let name = WatchLink.shared.deviceName
        let ready = WorkoutSender.isOnWatch(plan)
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup(title: T.watchGroup, first: true) {
                DSLane(title: name ?? T.watchFallbackName, detail: name == nil ? T.watchNone : ready ? T.watchReady(plan.title) : T.watchPending(plan.title)) {
                    DSStateBadge(tone: name == nil ? .neutral : ready ? .good : .attention, text: name == nil ? T.watchBadgeNone : ready ? T.watchBadgeReady : T.watchBadgePending)
                }
                if name == nil {
                    DSLaneAction(title: T.watchChoose) { WatchLink.shared.selectDevice() }
                } else if !ready {
                    DSLaneAction(title: T.watchResend, action: onResend)
                }
            }
            if name != nil {
                (ready ? Text(T.watchHintPrefix) + Text(T.watchHintApp).bold().foregroundStyle(BrandColors.text) + Text(T.watchHintSuffix) : Text(T.watchPendingHint))
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
