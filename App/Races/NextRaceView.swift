import SwiftUI
import LoopCore
import WorkoutAnalysis

struct NextRaceView: View {
    @Environment(AppModel.self) private var app
    let raceId: UUID
    @State private var model: NextRaceModel?
    @State private var showsEditor = false
    @State private var showsChat = false
    @State private var section: RaceSection?
    @State private var size = CGSize.zero

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if model?.isStale == true {
                    RefreshingLabel()
                }
                if let model, model.isLoaded, let info = model.info {
                    header(model, info: info)
                    sections(model, info: info)
                        .padding(.top, DSSpacing.s2)
                    Color.clear.frame(height: 1).id(RacesConstants.endAnchor)
                } else if model?.isLoaded == true {
                    Text(RacesConstants.emptyList).foregroundStyle(BrandColors.dim)
                } else {
                    SkeletonCards(heights: SkeletonConstants.racesHeights)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, 24)
        }
        .onChange(of: model?.isLoaded) { _, loaded in
            guard loaded == true, let anchor = Self.debugScrollAnchor() else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                proxy.scrollTo(anchor, anchor: .top)
            }
        }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { if $0.width != size.width { size = $0 } }
        .background(BrandBackground())
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(RacesConstants.editRace) { showsEditor = true }
            }
        }
        .dsModal(isPresented: $showsEditor, onDismiss: { Task { await reload() } }) {
            RaceEditorSheet(raceId: raceId)
        }
        .dsModal(isPresented: $showsChat) {
            if let model, let info = model.info {
                WorkoutChatSheet(activityId: RaceChatContextBuilder.key(raceId), context: chatContext(model, info: info), store: .races)
                    .presentationSizing(.page)
            }
        }
        .task { await reload() }
    }

    private static func debugScrollAnchor(defaults: UserDefaults = .standard) -> String? {
        #if DEBUG
        defaults.string(forKey: AppConstants.raceScrollDefaultsKey) == nil ? nil : RacesConstants.endAnchor
        #else
        return nil
        #endif
    }

    private func reload() async {
        if model == nil {
            model = await NextRaceModel.restored(container: app.container, raceId: raceId, snapshots: app.snapshots, onChange: { app.remoteSync.scheduleSync() })
        }
        let loaded = NextRaceModel(container: app.container, raceId: raceId, today: Day.today(), onChange: { app.remoteSync.scheduleSync() }, snapshots: app.snapshots)
        await loaded.load()
        guard !Task.isCancelled else { return }
        model = loaded
    }

    private func chatContext(_ model: NextRaceModel, info: RaceInfo) -> WorkoutChatContext {
        RaceChatContextBuilder.next(
            info: info, today: model.today,
            outlook: RaceOutlookFacts(today: model.outlook.today, sentence: model.goalSummary?.sentence),
            checklist: model.checklist, blockReading: model.blockReading, strategy: model.strategy,
            block: model.block, taper: model.taper, target: model.target, targetText: model.targetText
        )
    }

    @ViewBuilder
    private func sections(_ model: NextRaceModel, info: RaceInfo) -> some View {
        if showsBothSections {
            DSTwoColumns {
                Text(RacesConstants.preparationTitle).font(.title3.bold()).foregroundStyle(BrandColors.text).accessibilityAddTraits(.isHeader)
                preparation(model)
            } trailing: {
                Text(RacesConstants.raceDayTitle).font(.title3.bold()).foregroundStyle(BrandColors.text).accessibilityAddTraits(.isHeader)
                raceDay(model, info: info)
            }
        } else {
            let selected = section ?? RaceSection.initial(raceDay: info.day, today: model.today)
            VStack(alignment: .leading, spacing: DSLaneConstants.groupTop) {
                DSSegmentBar(options: RacesConstants.sectionOptions, selection: Binding { selected } set: { section = $0 })
                switch selected {
                case .preparation: preparation(model)
                case .raceDay: raceDay(model, info: info)
                }
            }
        }
    }

    private var showsBothSections: Bool {
        size.width - BrandConstants.screenPadding * 2 >= DSTwoColumnsConstants.minimumWidth && size.width > size.height
    }

    private func preparation(_ model: NextRaceModel) -> some View {
        RacePreparationCard(model: model) { showsChat = true }
    }

    private func raceDay(_ model: NextRaceModel, info: RaceInfo) -> some View {
        RaceDayCard(model: model, info: info, client: app.garminAccount.client)
    }

    private func header(_ model: NextRaceModel, info: RaceInfo) -> some View {
        let target = RaceTargetBuilder.target(info, prediction: model.outlook.today, today: model.today)
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(RacesText.nextCaption(info, dateText: target.dateText))
                .font(.footnote).foregroundStyle(BrandColors.dim)
            DSAnswerHeadline(primary: info.name, secondary: RaceCountdownText.title(weeks: target.weeks, days: target.days) + ".")
                .padding(.bottom, DSSpacing.s2)
            if target.goalSeconds == nil {
                Button { showsEditor = true } label: { goalBlock(target, weather: model.weather) }
                    .buttonStyle(.cardLink)
            } else {
                goalBlock(target, weather: model.weather)
            }
        }
    }

    private func goalBlock(_ target: RaceTargetData, weather: RaceWeatherReading?) -> some View {
        DSGoalBlock(
            title: RacesText.goalTitle(target.goalSeconds),
            gap: target.goalSeconds == nil ? RacesConstants.setGoal + RacesConstants.linkMark : target.remainingText,
            today: target.predictionSeconds,
            target: target.goalSeconds,
            leading: RacesText.todayAssessment(prediction: target.predictionSeconds, goal: target.goalSeconds),
            trailing: weather.map(RaceWeatherText.header)
        )
        .contentShape(Rectangle())
    }
}
