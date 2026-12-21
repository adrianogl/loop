import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore

struct SidebarRaceCard: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<RaceRecord> { $0.deletedAt == nil }) private var races: [RaceRecord]

    var body: some View {
        let today = Day.today()
        if let race = try? targetRace(in: context, today: today), let day = Day(iso: race.day) {
            VStack(alignment: .leading, spacing: 4) {
                DSSectionTitle(TodayConstants.sidebarRaceTitle)
                Text(race.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandColors.text)
                    .lineLimit(2)
                Text(TodayText.countdown(days: today.days(until: day), priority: race.priorityLevel.rawValue) ?? "")
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, DSLaneConstants.verticalPadding)
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            .padding(.horizontal, DSSpacing.s2)
            .id(races.count)
        }
    }
}
