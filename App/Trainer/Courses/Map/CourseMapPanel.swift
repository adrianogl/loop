import Metrics
import SwiftUI

struct CourseMapPanel: View {
    let model: CourseMapModel
    let resolved: ResolvedCourse
    let layout: CourseMapPageLayout

    private typealias C = CourseMapPageConstants

    var body: some View {
        ScrollView {
            Group {
                if layout.hasTwoColumns {
                    HStack(alignment: .top, spacing: C.columnSpacing) {
                        summary.frame(maxWidth: .infinity, alignment: .topLeading)
                        list.frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                    .padding(C.widePanelPadding)
                } else {
                    VStack(alignment: .leading, spacing: DSSpacing.s4) {
                        summary
                        list
                    }
                    .padding(DSSpacing.s5)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            CourseRouteHeadline(resolved: resolved)
            if model.plan.legs.count > 1 {
                DSSegmentBar(
                    options: model.plan.legs.map { DSSegmentOption(value: $0, title: CourseMapText.leg($0)) },
                    selection: Binding(get: { model.leg }, set: { model.choose($0) })
                )
            }
            if model.plan.hasAltitude, let scene = model.scene {
                CourseAltitudeExplorer(model: model, scene: scene, height: layout.hasTwoColumns ? C.wideChartHeight : C.chartHeight)
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        if let scene = model.scene {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(scene.stages) { stage in
                    CourseMapStageRow(stage: stage, isSelected: model.selected?.id == stage.id) { model.toggle(stage) }
                }
                ForEach(kinds, id: \.self) { kind in
                    CourseMarkLane(kind: kind, value: CourseMarkText.onTheWay(kind, scene.positions, leg: model.leg), isStrong: true)
                }
            }
        }
    }

    private var kinds: [CourseMarkKind] {
        guard resolved.hill?.outside == nil else { return [] }
        return [CourseMarkKind.water, .crossing].filter { kind in resolved.course.marks.contains { $0.kind == kind } }
    }
}

struct CourseMapStageRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let stage: CourseMapStage
    let isSelected: Bool
    let action: () -> Void

    private typealias C = CourseMapPageConstants

    var body: some View {
        if stage.place == .outside {
            row.accessibilityElement(children: .combine)
        } else {
            Button(action: action) { row }
                .buttonStyle(.plain)
                .accessibilityHint(CourseMapText.stageHint)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        }
    }

    private var row: some View {
        HStack(spacing: C.stageSpacing) {
            RoundedRectangle(cornerRadius: TrainerStageConstants.barRadius, style: .continuous)
                .fill(stage.terrain.map { CourseConstants.color(for: $0) } ?? TrainerConstants.color(for: stage.kind))
                .frame(width: C.stageBarWidth, height: TrainerStageConstants.barHeight)
                .accessibilityHidden(true)
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s1))
                : AnyLayout(HStackLayout(spacing: DSSpacing.s2))
            layout {
                VStack(alignment: .leading, spacing: 1) {
                    Text(stage.title).font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.text)
                    if !stage.detail.isEmpty { Text(stage.detail).font(.footnote).foregroundStyle(BrandColors.dim) }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let pace = stage.pace {
                    Text(pace).font(BrandFonts.number(TrainerStageConstants.valueSize)).foregroundStyle(BrandColors.text).fixedSize()
                }
            }
        }
        .padding(.vertical, C.stagePadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .padding(.horizontal, C.stageInset)
        .background(isSelected ? BrandColors.track : .clear, in: RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous))
        .contentShape(Rectangle())
        .padding(.horizontal, -C.stageInset)
    }
}
