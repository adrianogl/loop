import Insights
import SwiftUI

struct EvolutionSummaryView: View {
    let model: EvolutionModel
    let races: RaceListModel?
    let board: PlanBadgeBoard?
    let challenge: PhaseChallenge?
    let strengthPerWeek: Double?
    let onNewRace: () -> Void
    let onNewGoal: () -> Void
    let onChat: () -> Void

    @Environment(\.openURL) private var openURL

    private typealias C = EvolutionSummaryConstants
    private typealias T = EvolutionSummaryText

    private var timeGoal: (snapshot: GoalSnapshot, today: Double, target: Double)? {
        races?.goals.lazy.compactMap(TodayGoalBlock.timeGoal).first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DSAnswerHeadline(primary: T.headlinePrimary(model.verdictTitle), secondary: model.overallSentence)
            goalGroup
            predictionsGroup
            indicatorsGroup
            racesGroup
            moreGroup
            Menu {
                Button(C.newRace, systemImage: RacesConstants.addRaceSymbol, action: onNewRace)
                Button(C.newGoal, systemImage: RacesConstants.addGoalSymbol, action: onNewGoal)
            } label: {
                Label(C.newRaceOrGoal, systemImage: C.newRaceOrGoalSymbol)
            }
            .menuStyle(.button)
            .buttonStyle(.ds(.secondary))
            .padding(.top, C.blockSpacing)
            AskIntelligenceLink(title: WorkoutChatConstants.askEvolution, action: onChat)
                .padding(.top, DSSpacing.s3)
        }
    }

    @ViewBuilder
    private var goalGroup: some View {
        if let goal = timeGoal {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSectionTitle(C.goalTitle)
                TodayGoalBlock(snapshot: goal.snapshot, today: goal.today, target: goal.target)
            }
            .padding(.top, C.blockSpacing)
        } else if races?.isLoaded == true {
            DSLaneGroup(title: C.goalTitle) {
                emptyLane(C.noGoal, action: C.newGoal, perform: onNewGoal)
            }
            .padding(.top, C.blockSpacing - DSLaneConstants.groupTop)
        }
    }

    @ViewBuilder
    private var predictionsGroup: some View {
        let kinds = T.predictionKinds(data: model.cardData, goalKm: timeGoal?.snapshot.distanceKm)
        if !kinds.isEmpty {
            DSLaneGroup(title: C.predictionsTitle) {
                ForEach(kinds, id: \.self) { kind in
                    if let stats = model.cardData[kind]?.stats {
                        NavigationLink(value: EvolutionRoute.metric(kind)) {
                            DSLane(title: C.predictionLabels[kind] ?? "") {
                                valueWithDelta(EvolutionText.value(stats.current, EvolutionConstants.metricFormats[kind]), change: T.shortChange(kind: kind, stats: stats))
                            }
                        }
                        .buttonStyle(.cardLink)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var indicatorsGroup: some View {
        let indicators = model.indicators.filter { $0.kind != .racePrediction }
        if !indicators.isEmpty {
            DSLaneGroup(title: C.indicatorsTitle) {
                ForEach(indicators) { indicator in
                    DSLane(title: indicator.name, detail: indicator.windowed ? C.windowed : nil) {
                        HStack(alignment: .center, spacing: DSSpacing.s2) {
                            if model.isStale {
                                ProgressView().controlSize(.mini).tint(BrandColors.dim)
                            }
                            if indicator.today == nil {
                                DSLaneValue(text: C.noIndicatorValue, color: BrandColors.dim, style: .text)
                            } else {
                                valueWithDelta(
                                    indicator.todayText, change: indicator.shortDeltaText.map { ($0, indicator.trend) },
                                    color: model.isStale ? BrandColors.dim : BrandColors.text
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var racesGroup: some View {
        if let races, races.isLoaded {
            DSLaneGroup(title: C.racesTitle) {
                if races.completed.isEmpty && races.upcoming.isEmpty {
                    emptyLane(C.noRace, action: C.newRace, perform: onNewRace)
                }
                ForEach(races.completed.prefix(C.racesShown)) { row in
                    DSLane(title: row.name, detail: T.raceDetail(row)) {
                        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                            if row.isPR {
                                Text(C.record).font(.caption.weight(.bold)).foregroundStyle(BrandColors.record)
                            }
                            DSLaneValue(text: row.resultText ?? RacesConstants.noResult)
                        }
                    }
                }
                if !races.completed.isEmpty || !races.upcoming.isEmpty {
                    Button {
                        if let url = URL(string: C.racesURL) { openURL(url) }
                    } label: {
                        DSLaneLink(title: C.allRaces)
                    }
                    .buttonStyle(.cardLink)
                }
            }
        }
    }

    private var moreGroup: some View {
        DSLaneGroup(title: C.moreTitle) {
            NavigationLink(value: EvolutionRoute.running) {
                DSLane(title: C.running, value: C.runningDetail, color: BrandColors.dim, style: .text, showsChevron: true)
            }
            .buttonStyle(.cardLink)
            NavigationLink(value: EvolutionRoute.achievements) {
                DSLane(title: C.achievements, value: T.achievementsValue(board: board, challenge: challenge) ?? "", color: BrandColors.dim, style: .text, showsChevron: true)
            }
            .buttonStyle(.cardLink)
            if let strengthPerWeek {
                NavigationLink(value: EvolutionRoute.strength) {
                    DSLane(title: C.strength, value: T.strengthValue(perWeek: strengthPerWeek), color: BrandColors.dim, style: .text, showsChevron: true)
                }
                .buttonStyle(.cardLink)
            }
        }
    }

    private func valueWithDelta(_ value: String, change: (text: String, trend: IndicatorTrend)?, color: Color = BrandColors.text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            DSLaneValue(text: value, color: color)
            if let change, let trend = change.trend.shown {
                DSDelta(text: change.text, trend: trend)
            }
        }
    }

    private func emptyLane(_ title: String, action: String, perform: @escaping () -> Void) -> some View {
        DSLane(title: title, dimmed: true) {
            Button(action, action: perform)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.accent)
                .frame(minHeight: DSButtonConstants.height)
        }
    }
}
