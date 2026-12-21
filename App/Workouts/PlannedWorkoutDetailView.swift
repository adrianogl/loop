import GarminAPI
import Insights
import Storage
import SwiftData
import SwiftUI
import LoopCore
import WorkoutAnalysis

struct PlannedWorkoutDetailView: View {
    let plan: PlannedWorkout
    var week: [PlannedWorkout] = []
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var app
    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage(AppConstants.weeklyGoalDefaultsKey) private var weeklyGoal = 0
    @State private var briefing: PlannedBriefing?
    @State private var why: PlannedWhy?
    @State private var course: CourseSuggestion?
    @State private var packed: Set<String> = []
    @State private var chatContext: WorkoutChatContext?
    @State private var showsChat = false

    private typealias C = PlannedViewConstants

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TodayConstants.rowSpacing) {
                header
                if let briefing {
                    content(briefing)
                } else {
                    BrandLoader(size: .regular).frame(maxWidth: .infinity).padding(.vertical, 24)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, 16)
        }
        .background(BrandBackground())
        .task(id: plan.id) {
            rebuild()
            await loadExtras()
        }
        .sheet(isPresented: $showsChat) {
            if let chatContext {
                WorkoutChatSheet(activityId: plan.id, context: chatContext, store: .planned)
                    .presentationSizing(.page)
            }
        }
    }

    private var chatButton: some View {
        AskIntelligenceLink(title: WorkoutChatConstants.askPlanned) { showsChat = true }
    }

    private func rebuild() {
        var input = PlannedBriefingLoader.input(
            plan: plan, week: week, context: context, today: Day.today(),
            weeklyGoalKm: weeklyGoal, course: course, easyBand: app.trainer.easyPaceBand
        )
        input.zones = app.trainer.planZones
        let built = PlannedBriefingBuilder.briefing(input)
        briefing = built
        why = PlannedWhyBuilder.why(plan: plan, records: TrainerSendStore().records(), workout: Day(iso: plan.day).flatMap { app.trainer.todayRow(for: $0)?.workout })
        chatContext = PlannedChatContextBuilder.context(title: plan.title, dateText: dateText, input: input, briefing: built, goals: (try? goalSnapshots(context: context, today: Day.today())) ?? [])
    }

    private func loadExtras() async {
        if let client = app.garminAccount.client {
            course = await PlannedCourseFinder.suggestion(client: client, plannedMeters: plan.estimatedMeters ?? 0)
        }
        rebuild()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text([dateText, dayTag].compactMap { $0 }.joined(separator: C.headerSeparator))
                .font(.caption).foregroundStyle(BrandColors.dim)
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                if let km = plan.estimatedMeters.map({ $0 / WorkoutConstants.metersPerKilometer }), km > 0 {
                    Text(TodayText.decimal(km, fractionDigits: km.rounded() == km ? 0 : 1))
                        .font(BrandFonts.number(C.heroNumberSize)).foregroundStyle(BrandColors.text)
                    Text(C.kmUnit).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
                Text(PlanText.title(plan.title)).font(.headline).foregroundStyle(BrandColors.text)
                PlannedBadge()
            }
            Text(WorkoutConstants.plannedDetailSubtitle).font(.subheadline).foregroundStyle(BrandColors.dim)
        }
    }

    @ViewBuilder
    private func content(_ briefing: PlannedBriefing) -> some View {
        statsRow(briefing.stats)
        titled(C.summary) { summaryCard(briefing) }
        if !briefing.comparison.isEmpty { comparisonCard(briefing) }
        let cards = cards(briefing)
        ForEach(Array(stride(from: 0, to: cards.count, by: 2)), id: \.self) { index in
            pair {
                card(cards[index], briefing)
                if index + 1 < cards.count { card(cards[index + 1], briefing) }
            }
        }
    }

    private func titled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.sectionBottom) {
            DSSectionTitle(title).padding(.top, DSSpacing.sectionTop - TodayConstants.rowSpacing)
            content()
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func title(_ card: Card) -> String {
        switch card {
        case .how: C.how
        case .why: TrainerText.whyTitle
        case .reps: C.reps
        case .expect: C.expect
        case .previous: C.previous
        case .attention: C.attention
        case .planB: C.planB
        case .gel: gel.map(GelPlanText.sectionTitle) ?? ""
        case .carry: C.carry
        case .race: C.race
        }
    }

    private enum Card {
        case how, why, reps, expect, previous, attention, planB, gel, carry, race
    }

    private func cards(_ briefing: PlannedBriefing) -> [Card] {
        var cards: [Card] = [.how]
        if why != nil { cards.append(.why) }
        if !briefing.attention.isEmpty { cards.append(.attention) }
        if !briefing.reps.isEmpty { cards.append(.reps) }
        if !briefing.expectations.isEmpty { cards.append(.expect) }
        cards.append(.planB)
        if !briefing.previous.isEmpty { cards.append(.previous) }
        if gel != nil { cards.append(.gel) }
        cards.append(.carry)
        if briefing.raceNote != nil { cards.append(.race) }
        return cards
    }

    @ViewBuilder
    private func card(_ card: Card, _ briefing: PlannedBriefing) -> some View {
        titled(title(card)) { cardBody(card, briefing) }
    }

    @ViewBuilder
    private func cardBody(_ card: Card, _ briefing: PlannedBriefing) -> some View {
        switch card {
        case .how: howCard(briefing)
        case .why: whyCard
        case .reps: repsCard(briefing)
        case .expect: expectCard(briefing)
        case .previous: previousCard(briefing)
        case .attention: listCard(briefing.attention)
        case .planB: listCard(briefing.planB)
        case .gel: gelCard
        case .carry: carryCard(briefing.carry)
        case .race: textCard(briefing.raceNote ?? "")
        }
    }

    private func statsRow(_ stats: [BriefingStat]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: sizeClass == .regular ? max(stats.count, 1) : 2), alignment: .leading, spacing: 12) {
            ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                VStack(alignment: .leading, spacing: 2) {
                    Text(stat.value).font(BrandFonts.number(26)).foregroundStyle(BrandColors.text).lineLimit(1).minimumScaleFactor(0.7)
                    Text(stat.label).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func summaryCard(_ briefing: PlannedBriefing) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(briefing.summary).font(.body).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            if !briefing.tags.isEmpty {
                FlowTags(tags: briefing.tags)
            }
            if chatContext != nil { chatButton }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func howCard(_ briefing: PlannedBriefing) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if PlanText.singleStep(plan.steps) == nil {
                PlannedShape(steps: plan.steps).frame(height: TodayConstants.planShapeHeight)
            }
            ForEach(Array(briefing.phases.enumerated()), id: \.offset) { index, phase in
                if index > 0 { Divider().overlay(BrandColors.line) }
                PlannedPhaseRow(phase: phase)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var whyCard: some View {
        if let why {
            VStack(alignment: .leading, spacing: 8) {
                Text(why.rationale).font(.footnote).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                if let method = why.methodLine {
                    Text(method).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.dim)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func repsCard(_ briefing: PlannedBriefing) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(briefing.reps.enumerated()), id: \.offset) { index, rep in
                if index > 0 { Divider().overlay(BrandColors.line) }
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(rep.label).font(.subheadline.weight(.semibold)).frame(width: C.repLabelColumn, alignment: .leading)
                    Text(rep.pace).font(BrandFonts.number(16)).frame(width: C.repValueColumn, alignment: .leading)
                    if let heart = rep.heartRate {
                        Text(heart).font(BrandFonts.number(14)).foregroundStyle(BrandColors.dim).frame(width: C.repValueColumn, alignment: .leading)
                    }
                    Text(rep.note).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(BrandColors.text)
            }
            if let note = briefing.repsNote {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func expectCard(_ briefing: PlannedBriefing) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 10) {
                ForEach(Array(briefing.expectations.enumerated()), id: \.offset) { _, stat in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stat.value).font(BrandFonts.number(22)).foregroundStyle(BrandColors.text)
                        Text(stat.label).font(.caption).foregroundStyle(BrandColors.dim)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .overlay(ConcentricRectangle.dsInner.stroke(BrandColors.line, lineWidth: 1))
                }
            }
            if let note = briefing.expectationNote {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func previousCard(_ briefing: PlannedBriefing) -> some View {
        let longest = briefing.previous.map(\.kilometers).max() ?? 1
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(briefing.previous.enumerated()), id: \.offset) { _, run in
                HStack(spacing: 10) {
                    Text(run.day.chartDate.formatted(.dateTime.day().month(.abbreviated).locale(WorkoutConstants.locale)))
                        .font(.subheadline).lineLimit(1).fixedSize().frame(width: C.previousDateColumn, alignment: .leading)
                    GeometryReader { proxy in
                        Capsule().fill(BrandColors.track)
                            .overlay(alignment: .leading) {
                                Capsule().fill(BrandColors.neutralBar).frame(width: proxy.size.width * run.kilometers / longest)
                            }
                    }
                    .frame(height: 8)
                    Text("\(TodayText.decimal(run.kilometers, fractionDigits: 1)) km").font(BrandFonts.number(14)).frame(width: C.previousValueColumn, alignment: .trailing)
                    Text(WorkoutFormat.clock(run.paceSecondsPerKm)).font(BrandFonts.number(14)).frame(width: C.previousPaceColumn, alignment: .trailing)
                }
                .foregroundStyle(BrandColors.text)
            }
            if let note = briefing.previousNote {
                Text(note).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func listCard(_ items: [BriefingItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(mark(item.tone)).font(.subheadline.weight(.bold)).foregroundStyle(color(item.tone)).frame(width: C.markWidth, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                        Text(item.detail).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var gelCard: some View {
        if let gel {
            GelSection(plan: gel)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var gel: GelPlan? { app.trainer.gelPlan(plan) }

    private func carryCard(_ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button {
                    if packed.contains(item) { packed.remove(item) } else { packed.insert(item) }
                } label: {
                    Label(item, systemImage: packed.contains(item) ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline)
                        .foregroundStyle(packed.contains(item) ? BrandColors.accent : BrandColors.text)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func textCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func comparisonCard(_ briefing: PlannedBriefing) -> some View {
        PlanComparisonCard(rows: briefing.comparison, note: briefing.comparisonNote)
    }

    @ViewBuilder
    private func pair<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if sizeClass == .regular {
            HStack(alignment: .top, spacing: TodayConstants.rowSpacing) { content() }
                .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: TodayConstants.rowSpacing) { content() }
        }
    }

    private func color(_ tone: BriefingTone) -> Color {
        switch tone {
        case .good: BrandColors.accent
        case .info: BrandColors.dim
        case .warn: BrandColors.attentionText
        case .bad: BrandColors.danger
        }
    }

    private func mark(_ tone: BriefingTone) -> String {
        switch tone {
        case .good: C.goodMark
        case .info: C.infoMark
        case .warn: C.warnMark
        case .bad: C.badMark
        }
    }

    private var dayTag: String? {
        guard let day = Day(iso: plan.day) else { return nil }
        switch Day.today().days(until: day) {
        case 0: return WorkoutConstants.plannedToday
        case 1: return C.tomorrow
        default: return nil
        }
    }

    private var dateText: String {
        guard let day = Day(iso: plan.day) else { return plan.day }
        return day.chartDate.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(WorkoutConstants.locale))
    }
}

struct FlowTags: View {
    let tags: [BriefingTag]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { chips }
            VStack(alignment: .leading, spacing: 6) { chips }
        }
    }

    private var chips: some View {
        ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in
            DSChip(text: tag.text, tone: .neutral)
        }
    }
}

struct ElevationLine: View {
    let values: [Double]

    var body: some View {
        Canvas { context, size in
            guard values.count >= 2, let low = values.min(), let high = values.max() else { return }
            let span = max(high - low, 10)
            var path = Path()
            for (index, value) in values.enumerated() {
                let point = CGPoint(x: size.width * Double(index) / Double(values.count - 1), y: size.height - (value - low) / span * size.height)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            var area = path
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.addLine(to: CGPoint(x: 0, y: size.height))
            area.closeSubpath()
            context.fill(area, with: .color(BrandColors.fitness.opacity(0.18)))
            context.stroke(path, with: .color(BrandColors.fitness), lineWidth: 2)
        }
        .accessibilityHidden(true)
    }
}
