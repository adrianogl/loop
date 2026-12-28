import GarminAPI
import Insights
import LoopCore
import Storage
import SwiftData
import SwiftUI

struct PlannedWorkoutDetailView: View {
    let plan: PlannedWorkout
    var week: [PlannedWorkout] = []
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var app
    @AppStorage(AppConstants.weeklyGoalDefaultsKey) private var weeklyGoal = 0
    @AppStorage(GelPreferenceConstants.gramsDefaultsKey) private var gelGrams = GelPreferenceConstants.defaultGrams
    @State private var page: PlannedRunPageData?
    @State private var briefing: PlannedBriefing?
    @State private var course: CourseSuggestion?
    @State private var chatContext: WorkoutChatContext?
    @State private var showsChat = false
    @State private var width: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let page, let briefing {
                    PlannedRunPage(
                        data: page, briefing: briefing, gel: app.trainer.gelPlan(plan, grams: gelGrams), showsChat: chatContext != nil, width: width, onAsk: { showsChat = true }
                    )
                } else {
                    BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.vertical, 24)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .onGeometryChange(for: CGFloat.self) { max($0.size.width - BrandConstants.screenPadding * 2, 0) } action: { width = $0 }
        .background(BrandBackground())
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle(dateText)
        .task(id: plan.id) {
            rebuild()
            await loadExtras()
        }
        .dsModal(isPresented: $showsChat) {
            if let chatContext {
                WorkoutChatSheet(activityId: plan.id, context: chatContext, store: .planned)
                    .presentationSizing(.page)
            }
        }
    }

    private func rebuild() {
        let today = Day.today()
        let zones = app.trainer.planZones
        var input = PlannedBriefingLoader.input(
            plan: plan, week: week, context: context, today: today,
            weeklyGoalKm: weeklyGoal, course: course, easyBand: app.trainer.easyPaceBand
        )
        input.zones = zones
        let built = PlannedBriefingBuilder.briefing(input)
        briefing = built
        page = PlannedRunPageBuilder.page(PlannedRunPageInput(plan: plan, today: today, zones: zones, easyBand: app.trainer.easyPaceBand, trainer: trainerDay))
        chatContext = PlannedChatContextBuilder.context(title: plan.title, dateText: dateText, input: input, briefing: built, goals: (try? goalSnapshots(context: context, today: today)) ?? [])
    }

    private var trainerDay: PlannedTrainerDay? {
        let row = Day(iso: plan.day).flatMap(app.trainer.todayRow)
        guard let row, let workout = PlannedWhyBuilder.trainerWorkout(plan: plan, records: TrainerSendStore().records(), workout: row.workout),
              let reason = app.trainer.reason(for: workout) else { return nil }
        return PlannedTrainerDay(
            reason: reason, method: workout.method, difficulty: app.trainer.difficulty(for: row),
            name: workout.displayName, workName: TrainerText.mainWorkName(workout), caption: TrainerText.mainCaption(workout)
        )
    }

    private func loadExtras() async {
        if let client = app.garminAccount.client {
            course = await PlannedCourseFinder.suggestion(client: client, plannedMeters: plan.estimatedMeters ?? 0)
        }
        rebuild()
    }

    private var dateText: String {
        Day(iso: plan.day).map(TrainerText.longDate) ?? plan.day
    }
}
