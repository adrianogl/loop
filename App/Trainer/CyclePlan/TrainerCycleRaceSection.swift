import Insights
import LoopCore
import SwiftUI

struct TrainerCycleRaceSection: View {
    let plan: TrainerPlan
    let race: TrainerRaceOption
    let today: Day
    let onAction: (RaceCycleAction) -> Void

    private typealias T = TrainerCycleRaceText

    var body: some View {
        NavigationLink(value: TrainerRoute.race(race.id)) {
            DSLane(title: T.title(race, today: today), detail: placement, showsChevron: true) { countdown }
        }
        .buttonStyle(.cardLink)
        if let notice = raceCycleNotice(plan, raceId: race.id, raceDay: race.day, meters: race.distance, today: today) {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                TrainerWarningLine(text: TrainerCycleRaceConstants.warningTitle)
                Text(T.warning(notice)).font(.subheadline).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                Button(T.action(notice.action)) { onAction(notice.action) }
                    .buttonStyle(.ds(.secondary))
                    .padding(.top, DSSpacing.s1)
            }
        }
    }

    private var placement: String? {
        T.placement(raceCyclePlacement(plan, raceDay: race.day, today: today), continuous: plan.cycle?.continuous == true)
    }

    private var countdown: some View {
        let number = RaceCountdownText.number(today: today, race: race.day)
        return Text(number.value).font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(BrandColors.text)
            + Text(number.unit).font(.footnote).foregroundStyle(BrandColors.dim)
    }
}
