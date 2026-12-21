import Charts
import SwiftUI
import WorkoutAnalysis

struct LastRunCard: View {
    let lastRun: LastRunSummary
    var plannedKm: Double?

    private typealias C = TodayConstants
    private typealias L = LastRunConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(dateLine).font(.footnote).foregroundStyle(BrandColors.dim).padding(.bottom, DSSpacing.s2)
            header
            if let reading = lastRun.evolution ?? lastRun.reading {
                DSAnswerHeadline(primary: reading, level: .subpage)
                    .padding(.vertical, DSSpacing.s4)
            }
            DSLaneGroup {
                if let km = lastRun.kilometers { DSLane(title: L.distanceTitle, value: String(format: L.kmValueFormat, TodayText.decimal(km, fractionDigits: 1))) }
                if let pace = lastRun.paceSeconds {
                    DSLane(title: lastRun.isBlocks == true ? L.blocksPaceTitle : L.paceTitle, value: WorkoutFormat.clock(pace) + WorkoutConstants.paceUnit)
                }
                if let heartRate = lastRun.averageHeartRate {
                    DSLane(
                        title: lastRun.isBlocks == true ? L.blocksHeartRateTitle : L.heartRateTitle,
                        value: lastRun.heartRateHigh == true ? L.attentionPrefix + "\(heartRate)" : "\(heartRate)",
                        color: lastRun.heartRateHigh == true ? BrandColors.attentionText : BrandColors.text
                    )
                }
                if let climb = lastRun.elevationGain { DSLane(title: L.climbTitle, value: String(format: L.climbValueFormat, Int(climb.rounded()))) }
            }
            if let splits = lastRun.splits, splits.count > 1 {
                DSSectionTitle(L.chartTitle).padding(.top, DSLaneConstants.groupTop).padding(.bottom, DSSpacing.s2)
                paceChart(splits)
                if let shares = lastRun.zoneShares, shares.contains(where: { $0 > 0 }) { zones(shares).padding(.top, DSSpacing.s3) }
            }
            if let reading = lastRun.reading, lastRun.evolution != nil {
                Text(reading).font(.body).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true).padding(.top, DSSpacing.s4)
            }
            if let similar = lastRun.similar, !similar.isEmpty {
                DSLaneGroup(title: lastRun.kind.flatMap { L.recentTitles[$0] } ?? C.lastRunTitle) {
                    lane(date: currentDateText, km: lastRun.kilometers, climb: lastRun.elevationGain, pace: lastRun.paceSeconds, heartRate: lastRun.averageHeartRate, highlight: true)
                    ForEach(similar) { item in
                        lane(date: item.dateText, km: item.kilometers, climb: item.elevationGain, pace: item.paceSeconds, heartRate: item.averageHeartRate, highlight: false)
                    }
                }
            } else if lastRun.similar != nil {
                Text(String(format: L.noSimilarFormat, lastRun.kind.flatMap { L.kindNames[$0] } ?? "")).font(.caption).foregroundStyle(BrandColors.dim).padding(.top, DSSpacing.s4)
            } else if lastRun.evolution == nil {
                Text(C.lastRunNoComparison).font(.caption).foregroundStyle(BrandColors.dim).padding(.top, DSSpacing.s4)
            }
            if let notice = lastRun.notice {
                Text(String(format: C.warningLineFormat, notice))
                    .font(.subheadline)
                    .foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, DSSpacing.s4)
            }
            NavigationLink(value: TodayRoute.workout(lastRun.activityId)) { Text(L.openWorkout) }
                .buttonStyle(.ds(.primary))
                .padding(.top, DSSpacing.s6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dateLine: String {
        ([lastRun.dateText] + [lastRun.place, lastRun.durationText].compactMap { $0 }).joined(separator: L.compactDateSeparator)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: DSSpacing.s4) {
            if lastRun.scorePending {
                DSTrackOval(state: .waiting, scale: .workout, accessibilityName: ScoreConstants.breakdownTitle)
            } else if let score = lastRun.score {
                DSTrackOval(state: .score(score), scale: .workout, highlightsPerfect: true, accessibilityName: ScoreConstants.breakdownTitle)
            } else if lastRun.isFreeRun == true {
                DSChip(text: FreeRunConstants.chip)
            }
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(LastRunBuilder.compactTitle(lastRun))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let plannedKm, plannedKm > 0, let km = lastRun.kilometers {
                    Text(String(format: L.compactPlanFormat, Int((km / plannedKm * 100).rounded())))
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.dim)
                }
            }
        }
    }

    private func paceChart(_ splits: [LastRunSplit]) -> some View {
        let data = LastRunBuilder.chart(splits)
        return VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Chart {
                ForEach(data.pace) { point in
                    LineMark(x: .value("km", point.km), y: .value("pace", point.value), series: .value("Série", "pace"))
                        .foregroundStyle(BrandColors.text)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                }
                ForEach(data.heartRate) { point in
                    LineMark(x: .value("km", point.km), y: .value("FC", point.value), series: .value("Série", "fc"))
                        .foregroundStyle(BrandColors.intensityModerate)
                        .lineStyle(StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round, dash: L.heartRateDash))
                }
                if let fade = lastRun.fadeKm {
                    RuleMark(x: .value("km", fade))
                        .foregroundStyle(BrandColors.attention)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: -L.chartPaddingRatio...(1 + L.chartPaddingRatio))
            .frame(height: L.chartHeight)
            HStack {
                Text(L.chartLegendLine)
                Spacer()
                if let fade = lastRun.fadeKm {
                    Text(String(format: L.fadeFormat, fade)).foregroundStyle(BrandColors.attentionText)
                }
            }
            .font(.caption2)
            .foregroundStyle(BrandColors.dim)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(chartAccessibility)
    }

    private var chartAccessibility: String {
        var text = "\(L.chartLegendPace) e \(L.chartLegendHeartRate)"
        if let fade = lastRun.fadeKm { text += ", " + String(format: L.fadeFormat, fade) }
        return text
    }

    private func zones(_ shares: [Double]) -> some View {
        let total = shares.reduce(0, +)
        return GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(Array(shares.enumerated()), id: \.offset) { index, share in
                    if share > 0 {
                        ZoneColorBar(zone: index + 1).frame(width: max(proxy.size.width * share / total - 2, 1))
                    }
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: L.zonesHeight)
        .accessibilityHidden(true)
    }

    private var currentDateText: String {
        lastRun.day.map { LastRunBuilder.dateText($0.chartDate) } ?? ""
    }

    private func lane(date: String, km: Double?, climb: Double?, pace: Double?, heartRate: Int?, highlight: Bool) -> some View {
        let distance = km.map { value -> String in
            let text = TodayText.decimal(value, fractionDigits: 1)
            guard let climb, climb > L.climbShown else { return String(format: L.rowFormat, text) }
            return String(format: L.rowClimbFormat, text, Int(climb.rounded()))
        }
        let value = [pace.map { WorkoutFormat.clock($0) }, heartRate.map { "\($0)" }].compactMap { $0 }.joined(separator: L.compactDateSeparator)
        return DSLane(title: [date, distance].compactMap { $0 }.joined(separator: L.compactDateSeparator), value: value, color: highlight ? BrandColors.text : BrandColors.dim, dimmed: !highlight)
    }
}
