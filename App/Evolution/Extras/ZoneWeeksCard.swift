import LoopCore
import SwiftUI
import WorkoutAnalysis

struct ZoneWeeksCard: View {
    let weeks: [ZoneWeek]

    private typealias C = EvolutionExtrasConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(C.zonesTitle)
            if let share = EvolutionExtras.easyShare(weeks) {
                Text(String(format: C.zonesFootFormat, Int((share * 100).rounded()), C.zoneWeeks))
                    .font(.subheadline).foregroundStyle(BrandColors.text)
            }
            ZoneWeekBars(weeks: weeks)
                .frame(height: C.chartHeight)
                .accessibilityHidden(true)
            HStack {
                ForEach(axisWeeks, id: \.self) { day in
                    Text(day.chartDate.formatted(.dateTime.day().month(.abbreviated).locale(WorkoutConstants.locale)))
                    if day != axisWeeks.last { Spacer() }
                }
            }
            .font(.caption2).foregroundStyle(BrandColors.dim)
            HStack(spacing: DSSpacing.s3) {
                ForEach(Array(C.zoneLabels.enumerated()), id: \.offset) { index, label in
                    HStack(spacing: DSSpacing.s1) {
                        ZoneColorBar(zone: index + 1)
                            .frame(width: DSLegendConstants.square, height: DSLegendConstants.square)
                            .clipShape(RoundedRectangle(cornerRadius: C.legendCorner))
                        Text(label).font(.caption2).foregroundStyle(BrandColors.dim)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

extension ZoneWeeksCard {
    private var axisWeeks: [Day] {
        guard let first = weeks.first?.start, let last = weeks.last?.start else { return [] }
        return first == last ? [first] : [first, last]
    }
}

struct ZoneWeekBars: View {
    let weeks: [ZoneWeek]

    private typealias C = EvolutionExtrasConstants

    var body: some View {
        let top = max(weeks.map { $0.seconds.reduce(0, +) }.max() ?? 1, 1)
        return GeometryReader { proxy in
            HStack(alignment: .bottom, spacing: C.barSpacing) {
                ForEach(weeks, id: \.start) { week in
                    VStack(spacing: 0) {
                        ForEach(Array(week.seconds.enumerated().reversed()), id: \.offset) { zone, seconds in
                            ZoneColorBar(zone: zone + 1)
                                .frame(height: proxy.size.height * seconds / top)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: C.barCorner))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
        }
    }
}

struct RecordLanes: View {
    let records: [PersonalRecord]
    let now: Date
    @Environment(\.openURL) private var openURL

    private typealias C = EvolutionExtrasConstants

    var body: some View {
        DSLaneGroup(title: C.recordsTitle) {
            if records.isEmpty {
                DSLane(title: C.recordsEmpty, dimmed: true)
            } else {
                ForEach(Array(C.records.enumerated()), id: \.offset) { _, target in
                    let record = EvolutionExtras.record(for: target.meters, in: records)
                    if let id = record?.activityId, let url = URL(string: DeepLink.workoutURL(id)) {
                        Button { openURL(url) } label: { lane(target.label, record: record) }
                            .buttonStyle(.cardLink)
                    } else {
                        lane(target.label, record: record)
                    }
                }
            }
        }
    }

    private func lane(_ label: String, record: PersonalRecord?) -> some View {
        guard let record else {
            return DSLane(title: label, value: C.recordMissing, color: BrandColors.dim, style: .text, dimmed: true)
        }
        let isRecent = now.timeIntervalSince(record.date) <= Double(C.recentDays) * C.secondsPerDay
        return DSLane(
            title: label, detail: [record.source, dateText(record.date)].joined(separator: C.detailJoiner),
            value: (isRecent ? C.recentMark : "") + WorkoutFormat.clock(record.seconds), color: isRecent ? BrandColors.record : BrandColors.text
        )
    }

    private func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = WorkoutConstants.locale
        formatter.dateFormat = C.recordDateFormat
        return formatter.string(from: date)
    }
}
