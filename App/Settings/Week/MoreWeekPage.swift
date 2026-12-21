import SwiftUI
import LoopCore

struct MoreWeekPage: View {
    @Environment(AppModel.self) private var model

    private typealias T = WeekStartText

    var body: some View {
        TrainerPlanPageFrame(title: T.title) {
            DSLaneGroup(title: T.startSection, first: true) {
                ForEach(WeekStart.allCases, id: \.self) { start in
                    DSLaneCheck(title: T.option(start), checked: model.week.start == start) {
                        Task { await model.week.choose(start) }
                    }
                }
            }
            WeekStripView(start: model.week.start)
                .padding(.top, DSSpacing.s2)
            Text(T.footer).font(.footnote).foregroundStyle(BrandColors.dim)
            DSLaneGroup(title: T.garminSection) {
                WeekGarminStatusRow(status: model.week.garmin, start: model.week.start)
            }
            if let notice = T.notice(model.week.garmin) {
                Text(notice.text).font(.footnote).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            }
            if model.week.garmin.needsAttention {
                Button(T.action(model.week.garmin, start: model.week.start)) { Task { await model.week.resolveGarmin() } }
                    .buttonStyle(.ds(.primary))
                    .disabled(model.week.garmin == .adjusting)
            }
        }
        .task { await model.week.checkGarmin() }
    }
}

struct WeekStripView: View {
    let start: WeekStart

    private typealias C = WeekStartConstants

    var body: some View {
        HStack(spacing: C.stripSpacing) {
            ForEach(Array(WeekStartText.stripLabels(start).enumerated()), id: \.offset) { index, label in
                VStack(spacing: C.stripSpacing) {
                    Text(label).font(.caption2.weight(.semibold)).foregroundStyle(index == 0 ? BrandColors.text : BrandColors.dim)
                    RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous)
                        .fill(index == 0 ? BrandColors.intensityHard : BrandColors.iconTile)
                        .frame(height: C.stripCellHeight)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WeekStartText.option(start))
    }
}

struct WeekGarminStatusRow: View {
    let status: WeekGarminStatus
    let start: WeekStart

    private typealias T = WeekStartText

    var body: some View {
        DSLane(title: T.garminFirstDay, detail: detail) {
            DSStateBadge(tone: tone, text: badge)
        }
    }

    private var tone: DSStateTone {
        switch status {
        case .matching: .good
        case .differs, .failed, .unreadable: .attention
        case .unknown, .checking, .adjusting, .notConnected: .neutral
        }
    }

    private var badge: String {
        switch status {
        case .unknown, .checking: T.checkingBadge
        case .adjusting: T.adjustingBadge
        case .matching(let date): T.badge(T.checked(date))
        case .differs(let garmin): T.badge(T.option(garmin))
        case .failed(let garmin): garmin.map { T.badge(T.option($0)) } ?? T.differentBadge
        case .unreadable: T.unreadableBadge
        case .notConnected: T.notConnectedBadge
        }
    }

    private var detail: String? {
        switch status {
        case .unknown, .checking: T.checking
        case .adjusting: T.adjustingDetail
        case .matching: T.matching(start)
        case .differs, .failed, .unreadable: T.notice(status)?.title
        case .notConnected: T.notConnectedDetail
        }
    }
}
