import SwiftUI
import WorkoutAnalysis

struct BlocksSection: View {
    let blocks: [WorkoutBlock]
    let sections: [WorkoutSection]
    let showsTarget: Bool
    var workoutName: String?
    @State private var expanded: Set<Int>
    @State private var selection: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = WorkoutBarConstants

    init(blocks: [WorkoutBlock], sections: [WorkoutSection], showsTarget: Bool, workoutName: String? = nil, expanded: Set<Int> = [], selection: Int? = nil) {
        self.blocks = blocks
        self.sections = sections
        self.showsTarget = showsTarget
        self.workoutName = workoutName
        _expanded = State(initialValue: expanded)
        _selection = State(initialValue: selection)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(sections) { section in
                row(section)
            }
            if sections.contains(where: \.hasTiles) {
                Text(WorkoutBarText.sectionHint(sections)).font(.footnote).foregroundStyle(BrandColors.dim).padding(.top, DSSpacing.s1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ section: WorkoutSection) -> some View {
        let strides = section.kind == .strides
            ? StridesSummaryBuilder.summary(section.positions, blocks: blocks, hills: TrainerHillsText.isHillRun(workoutName)) : nil
        return VStack(alignment: .leading, spacing: DSSpacing.s3) {
            if section.hasTiles {
                title(section, tone: tone(section, strides: strides)).accessibilityElement(children: .combine)
                tiles(section.efforts)
                if let bar = section.efforts.first(where: { $0.id == selection }) {
                    StretchDetailView(bar: bar, section: section, note: strides?.note)
                }
            } else {
                foldable(section, tone: tone(section, strides: strides), note: strides?.note)
            }
        }
        .padding(.vertical, DSSpacing.s4)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .opacity(section.efforts.allSatisfy(\.isMissing) ? WorkoutDetailConstants.notExecutedOpacity : 1)
    }

    @ViewBuilder
    private func foldable(_ section: WorkoutSection, tone: DSStateTone?, note: String?) -> some View {
        Button {
            withAnimation(.snappy) {
                if expanded.contains(section.id) { expanded.remove(section.id) } else { expanded.insert(section.id) }
            }
        } label: {
            title(section, tone: tone).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(expanded.contains(section.id) ? DSFoldConstants.open : DSFoldConstants.closed)
        if expanded.contains(section.id) {
            if section.efforts.count == 1, !section.efforts[0].isMissing {
                StretchDetailView(bar: section.efforts[0], section: section, note: note)
            } else {
                WorkoutSectionDetails(section: section, note: note)
            }
        }
    }

    private func title(_ section: WorkoutSection, tone: DSStateTone?) -> some View {
        HStack(alignment: .center, spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: 1) {
                Text(section.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                if let detail = WorkoutBarText.detail(section) {
                    Text(detail).font(.footnote.monospacedDigit()).foregroundStyle(BrandColors.dim)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 0) {
                Text(WorkoutBarText.pace(section.averages)).font(BrandFonts.number(C.sectionValueSize)).foregroundStyle(BrandColors.text)
                if let caption = caption(section) {
                    Text(caption).font(.footnote.monospacedDigit()).foregroundStyle(BrandColors.dim)
                }
            }
            .fixedSize()
            if showsTarget {
                Text(tone?.mark ?? "")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(tone?.color ?? BrandColors.dim)
                    .fixedSize()
                    .frame(minWidth: WorkoutDetailConstants.dotColumnWidth)
                    .accessibilityLabel(tone == .attention ? WorkoutSectionConstants.offTarget : tone == nil ? "" : WorkoutSectionConstants.onTarget)
            }
        }
    }

    private func caption(_ section: WorkoutSection) -> String? {
        guard section.kind != .strides, section.kind != .repeats else { return C.average }
        let zone = section.positions.map { blocks[$0] }.filter { $0.kind != .recovery }.count == 1 ? section.positions.first.flatMap { blocks[$0].dominantZone } : nil
        return section.averages.heartRate.map { WorkoutSectionText.heartRate($0, zone: zone) }
    }

    private func tone(_ section: WorkoutSection, strides: StridesSummary?) -> DSStateTone? {
        if let strides {
            return strides.status == .inTarget ? .good : strides.status == .slower ? .attention : nil
        }
        let targeted = section.positions.map { blocks[$0] }.filter { $0.kind != .recovery && $0.status != .noTarget }
        guard !targeted.isEmpty, !targeted.allSatisfy({ $0.status == .notExecuted }) else { return nil }
        return targeted.allSatisfy(TargetFitBuilder.isOnTarget) ? .good : .attention
    }

    private func tiles(_ efforts: [WorkoutBar]) -> some View {
        let isDimmed = efforts.contains { $0.id == selection }
        let columns = typeSize.isAccessibilitySize ? C.largeTextTileColumns : C.tileColumns
        let rows = stride(from: 0, to: efforts.count, by: columns).map { Array(efforts[$0..<min($0 + columns, efforts.count)]) }
        return Grid(horizontalSpacing: C.tileSpacing, verticalSpacing: C.tileSpacing) {
            ForEach(rows, id: \.first?.id) { row in
                GridRow {
                    ForEach(row) { bar in
                        Button {
                            withAnimation(.snappy) { selection = selection == bar.id ? nil : bar.id }
                        } label: {
                            WorkoutBarTile(bar: bar)
                                .opacity(isDimmed && selection != bar.id ? C.unselectedOpacity : 1)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(WorkoutBarText.sentence(bar))
                        .accessibilityValue(selection == bar.id ? DSFoldConstants.open : DSFoldConstants.closed)
                    }
                    ForEach(row.count..<columns, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                    }
                }
            }
        }
    }
}

struct WorkoutBarTile: View {
    let bar: WorkoutBar

    private typealias C = WorkoutBarConstants

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous)
        VStack(spacing: 0) {
            Text(WorkoutBarText.value(bar)).font(BrandFonts.number(C.tileValueSize)).foregroundStyle(BrandColors.text)
            Text(bar.shortName).font(.caption2).foregroundStyle(BrandColors.dim)
        }
        .lineLimit(1)
        .minimumScaleFactor(C.minimumTextScale)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, DSSpacing.tight)
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity)
        .background {
            switch bar.fit {
            case .onTarget, .none: shape.fill(BrandColors.track)
            case .above: shape.strokeBorder(BrandColors.accent, lineWidth: C.borderWidth)
            case .below: shape.strokeBorder(BrandColors.accent, style: StrokeStyle(lineWidth: C.borderWidth, dash: C.borderDash))
            }
        }
        .opacity(bar.isMissing ? WorkoutDetailConstants.notExecutedOpacity : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WorkoutBarText.sentence(bar))
    }
}
