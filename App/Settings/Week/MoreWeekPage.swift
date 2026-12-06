import SwiftUI
import TrainingCore

struct MoreWeekPage: View {
    @Environment(AppModel.self) private var model

    private typealias T = WeekStartText

    var body: some View {
        MoreForm(title: T.title) {
            Section {
                Picker(T.startSection, selection: Binding(get: { model.week.start }, set: { value in Task { await model.week.choose(value) } })) {
                    ForEach(WeekStart.allCases, id: \.self) { start in
                        Text(T.option(start)).tag(start)
                    }
                }
                .pickerStyle(.segmented)
                WeekStripView(start: model.week.start)
            } header: {
                DSSectionTitle(T.startSection)
            } footer: {
                Text(T.footer)
            }
            Section {
                WeekGarminStatusRow(status: model.week.garmin, start: model.week.start)
                if model.week.garmin.needsAttention {
                    Button(T.action(model.week.garmin, start: model.week.start)) { Task { await model.week.resolveGarmin() } }
                        .buttonStyle(DSButtonStyle(role: .primary))
                        .disabled(model.week.garmin == .adjusting)
                }
            } header: {
                DSSectionTitle(T.garminSection)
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
                    Text(label).font(.caption2.weight(.semibold)).foregroundStyle(BrandColors.dim)
                    RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous)
                        .fill(index == 0 ? BrandColors.accentFill : BrandColors.iconTile)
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
    private typealias C = WeekStartConstants

    var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.s3) {
            Circle()
                .fill(color)
                .frame(width: C.statusDotSize, height: C.statusDotSize)
                .padding(.top, C.statusDotTopPadding)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(BrandColors.text)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var color: Color {
        switch status {
        case .matching: BrandColors.accent
        case .differs, .failed, .unreadable: BrandColors.attention
        case .unknown, .checking, .adjusting, .notConnected: BrandColors.dim
        }
    }

    private var title: String {
        switch status {
        case .unknown, .checking: T.checking
        case .adjusting: T.adjusting
        case .matching: T.matching(start)
        case .differs, .failed, .unreadable: T.notice(status)?.title ?? T.unreadable
        case .notConnected: T.notConnected
        }
    }

    private var detail: String? {
        switch status {
        case .unknown, .checking: nil
        case .adjusting: T.adjustingDetail
        case .matching(let date): T.checked(date)
        case .differs, .failed, .unreadable: T.notice(status)?.text
        case .notConnected: T.notConnectedDetail
        }
    }
}
