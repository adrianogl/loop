import SwiftUI

struct EvolutionStrengthPage: View {
    let model: StrengthModel

    private typealias C = EvolutionStrengthConstants
    private typealias T = StrengthText

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    (Text(T.averageLabel(model.averagePerWeek)).font(BrandFonts.number(C.numberSize)).foregroundStyle(BrandColors.text)
                        + Text(C.perWeekSuffix).font(.title3).foregroundStyle(BrandColors.dim))
                    if !model.loadSeries.isEmpty {
                        DSAnswerHeadline(primary: T.loadsHeadline(model.loadSeries), secondary: T.loadsTopRise(model.loadSeries), size: DSAnswerHeadlineConstants.detailSize)
                    }
                    StrengthFrequencyBars(counts: model.weeklyCounts)
                    Text(C.frequencyCaption).font(.caption).foregroundStyle(BrandColors.dim)
                }
                DSLaneGroup(title: T.loadsTitle) {
                    if model.loadSeries.isEmpty {
                        DSLane(title: T.loadsEmpty, dimmed: true)
                    }
                    ForEach(model.loadSeries.prefix(StrengthConstants.loadsCardLimit)) { series in
                        NavigationLink { StrengthLoadDetailView(model: model, key: series.key) } label: { StrengthLoadRow(series: series) }
                            .buttonStyle(.cardLink)
                    }
                    if !model.loadSeries.isEmpty {
                        NavigationLink { StrengthLoadsView(model: model) } label: { DSLaneLink(title: T.seeAllLoads) }
                            .buttonStyle(.cardLink)
                    }
                }
                DSLaneGroup(title: C.groupsTitle) {
                    let totals = model.weekGroupTotals
                    let top = max(totals.first?.sets ?? 1, 1)
                    if totals.isEmpty { DSLane(title: T.noWeek, dimmed: true) }
                    ForEach(totals.prefix(StrengthConstants.evolutionGroupsLimit)) { total in
                        HStack(spacing: DSSpacing.s2) {
                            Text(T.groupName(total.group))
                                .font(.subheadline)
                                .foregroundStyle(BrandColors.text)
                                .frame(width: C.groupNameWidth, alignment: .leading)
                            HStack(spacing: DSSpacing.s2) {
                                GeometryReader { proxy in
                                    Capsule()
                                        .fill(BrandColors.text)
                                        .frame(width: max(C.barMinimum, proxy.size.width * total.sets / top), height: C.barHeight)
                                        .frame(maxHeight: .infinity, alignment: .center)
                                }
                                .frame(height: C.barHeight * 2)
                                DSLaneValue(text: "\(Int(total.sets.rounded()))").frame(width: C.countWidth, alignment: .trailing)
                            }
                        }
                        .padding(.vertical, DSLaneConstants.verticalPadding)
                        .padding(.horizontal, DSLaneConstants.horizontalPadding)
                        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                        .accessibilityElement(children: .combine)
                    }
                    NavigationLink { StrengthVolumeView(model: model) } label: { DSLaneLink(title: C.groupsLink) }
                        .buttonStyle(.cardLink)
                }
                HStack(spacing: DSSpacing.s2) {
                    Text(C.footer).font(.caption).foregroundStyle(BrandColors.dim)
                    DSChip(text: C.mfit)
                }
                .padding(.top, DSSpacing.s4)
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(C.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
