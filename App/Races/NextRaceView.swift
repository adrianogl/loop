import SwiftUI
import LoopCore
import WorkoutAnalysis

struct NextRaceView: View {
    @Environment(AppModel.self) private var app
    let raceId: UUID
    @State private var model: NextRaceModel?
    @State private var showsEditor = false
    @State private var showsChat = false

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if model?.isStale == true {
                    RefreshingLabel()
                }
                if let model, model.isLoaded, let info = model.info {
                    header(model, info: info)
                    VStack(alignment: .leading, spacing: 0) {
                        RaceChecklistCard(items: model.checklist)
                        RaceBlockCard(block: model.block, today: model.today, reading: model.blockReading, longest: model.weeklyLongest)
                            .id(RacesConstants.blockAnchor)
                        if let taper = model.taper {
                            RaceTaperCard(plan: taper)
                        }
                        RaceDayCard(model: model, info: info, client: app.garminAccount.client)
                        AskIntelligenceLink(title: WorkoutChatConstants.askRace) { showsChat = true }
                            .padding(.top, DSSpacing.s3)
                    }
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
        .background(BrandBackground())
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(RacesConstants.editRace) { showsEditor = true }
            }
        }
        .sheet(isPresented: $showsEditor, onDismiss: { Task { await reload() } }) {
            RaceEditorSheet(raceId: raceId)
        }
        .sheet(isPresented: $showsChat) {
            if let model, let info = model.info {
                WorkoutChatSheet(activityId: RaceChatContextBuilder.key(raceId), context: chatContext(model, info: info), store: .races)
                    .presentationSizing(.page)
            }
        }
        .task { await reload() }
    }

    private static func debugScrollAnchor(defaults: UserDefaults = .standard) -> String? {
        #if DEBUG
        switch defaults.string(forKey: AppConstants.raceScrollDefaultsKey) {
        case "bloco": return RacesConstants.blockAnchor
        case .some: return RacesConstants.endAnchor
        case .none: return nil
        }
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
            outlook: RaceOutlookFacts(today: model.outlook.today, raceDay: model.outlook.raceDay?.mid, sentence: model.goalSummary?.sentence),
            checklist: model.checklist, blockReading: model.blockReading, strategy: model.strategy,
            block: model.block, taper: model.taper, targetText: model.targetText
        )
    }

    private func header(_ model: NextRaceModel, info: RaceInfo) -> some View {
        let target = RaceTargetBuilder.target(info, todayPrediction: model.outlook.today, raceDayPrediction: model.outlook.raceDay?.mid, today: model.today)
        let sentence = RacesText.nextHeadline(target: target, summary: model.goalSummary, hasGoal: info.goalSeconds != nil)
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(RacesText.nextCaption(info, dateText: target.dateText))
                .font(.caption).foregroundStyle(BrandColors.dim)
            Text(info.name)
                .font(.headline).foregroundStyle(BrandColors.text)
            Text(target.predictionSeconds.map(WorkoutFormat.clock) ?? RacesConstants.noValue)
                .font(BrandFonts.number(RacesConstants.heroNumberSize))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(RacesConstants.numberScale)
            Text(RacesText.goalLine(goal: target.goalSeconds, days: target.days))
                .font(BrandFonts.number(RacesConstants.targetGoalSize))
                .foregroundStyle(BrandColors.dim)
            DSAnswerHeadline(primary: sentence.primary, secondary: sentence.secondary, size: DSAnswerHeadlineConstants.detailSize)
            if let weather = model.weather {
                RaceWeatherLine(reading: weather)
            }
        }
    }
}
