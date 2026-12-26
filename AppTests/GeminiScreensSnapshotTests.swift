import Insights
import LoopCore
import Storage
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct GeminiScreensSnapshotTests {
    private typealias F = PageTextFixtures
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private func written(_ source: PageSource, parts: [String: String]? = nil, topics: [SummaryTopic]? = nil) -> WrittenPage {
        .resolve(gemini: PageText(version: source.version, topics: topics, parts: parts), apple: [:], source: source)
    }

    @Test func settings() async throws {
        func page(hasKey: Bool, pause: GeminiPauseReason? = nil, spending: GeminiSpending? = nil, credit: GeminiCredit? = nil) -> some View {
            VStack(alignment: .leading, spacing: 10) {
                GeminiKeyCard(hasKey: hasKey, pause: pause, isOn: .constant(true), save: { _ in .valid }, remove: {})
                NarrativeSharingLists()
                if let spending {
                    GeminiSpendingView(spending: spending)
                    GeminiCreditForm(credit: credit) { _ in }
                    Text(GeminiSpendingConstants.footer).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: BrandConstants.readableWidth)
            .frame(maxWidth: .infinity)
        }
        let balance = GeminiCreditBalance(purchased: 30_090_000, remaining: 28_750_000, expires: "2027-12-25", isExpired: false)
        let normal = GeminiSpending(month: GeminiSettingsTests.month, balance: balance, monthName: "dezembro", nextMonthName: "janeiro")
        var conversation = normal
        conversation.month.uses[.conversation] = GeminiUseTotal(count: 99, micros: 990_000)
        conversation.month.uses[.closing] = nil
        conversation.conversationLimit = true
        var month = normal
        month.month.uses[.workout] = GeminiUseTotal(count: 36, micros: 2_640_000)
        month.balance = nil
        month.monthLimit = true
        try await capture("ajustes-sem-chave", page(hasKey: false), height: 1_000)
        try await capture("ajustes-com-chave", page(hasKey: true, spending: normal, credit: GeminiCredit(micros: 1, day: "2026-12-25")), height: 1_560)
        try await capture("ajustes-limite-conversa", page(hasKey: true, spending: conversation, credit: GeminiCredit(micros: 1, day: "2026-12-25")), height: 1_660)
        try await capture("ajustes-limite-mes", page(hasKey: true, pause: .noCredit, spending: month), height: 1_560)
    }

    @Test func adjustWarnsBeforeAnyQuestionIsSent() async throws {
        #expect(TrainerAskedChangeConstants.notice.hasPrefix("Perguntar e Pedir mudança enviam ao Google"))
        guard Self.output != nil else { return }
        let defaults = GeminiFixtures.defaults()
        DetailedNarrativePreference(defaults: defaults).set(true)
        let store = TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), defaults: defaults)
        try store.save(TrainerMissedCardTests.plan())
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(), remoteKeyStore: MemoryKeyStore(nil),
            watchTokenStore: MemoryKeyStore(nil), geminiKeyStore: MemoryKeyStore(GeminiFixtures.key), remoteDefaults: defaults, trainerStore: store,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false
        )
        await app.trainer.load()
        try await capture("ajustar-aviso", TrainerAdjustView(entry: TrainerAdjustEntry()).environment(app), height: 900)
    }

    private static func shifted(_ plan: TrainerPlan, to start: Day) -> TrainerPlan {
        var plan = plan
        for index in plan.workouts.indices { plan.workouts[index].day = start.adding(days: index) }
        for index in plan.weeks.indices { plan.weeks[index].start = start }
        return plan
    }

    @Test func textIsAskedAsSoonAsThePageOpens() async throws {
        let defaults = GeminiFixtures.defaults()
        let start = Day.today().weekStart.adding(days: -7)
        let store = TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), defaults: defaults)
        try store.save(Self.shifted(TrainerMissedCardTests.plan(), to: start))
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(), remoteKeyStore: MemoryKeyStore(nil),
            watchTokenStore: MemoryKeyStore(nil), geminiKeyStore: MemoryKeyStore(nil), remoteDefaults: defaults, trainerStore: store,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, appleWriter: AppleTextWriter(isAvailable: { true }, respond: { _, prompt in GeminiFixtures.joined(prompt) })
        )
        await app.trainer.load()
        let week = try #require(await app.weekSource(start))
        let race = PageSource.race(F.summary(), extra: await app.raceFacts(F.summary()))
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: VStack { ClosedWeekTextView(start: start); RaceTextView(summary: F.summary()) }.environment(app))
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        for _ in 0..<100 where !(isWritten(week, app) && isWritten(race, app)) { try await Task.sleep(for: .milliseconds(50)) }
        #expect(isWritten(week, app))
        #expect(isWritten(race, app))
    }

    private func isWritten(_ source: PageSource, _ app: AppModel) -> Bool {
        app.pages.written(source).parts.values.contains { $0.source == .apple }
    }

    @Test func closedWeekShowsTheTextAboveTheDays() async throws {
        let defaults = GeminiFixtures.defaults()
        let store = TrainerStore(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json"), defaults: defaults)
        let start = Day.today().weekStart.adding(days: -7)
        try store.save(Self.shifted(TrainerMissedCardTests.plan(), to: start))
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(), remoteKeyStore: MemoryKeyStore(nil),
            watchTokenStore: MemoryKeyStore(nil), geminiKeyStore: MemoryKeyStore(nil), remoteDefaults: defaults, trainerStore: store,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, appleWriter: AppleTextWriter(isAvailable: { false }, respond: { _, _ in nil })
        )
        await app.trainer.load()
        let source = try #require(await app.weekSource(start))
        PageTextStore(defaults: defaults).save(PageText(version: source.version, topics: nil, parts: F.weekParts), .week, key: start.iso)
        #expect(app.pages.written(source).parts.values.contains { $0.source == .gemini })
        try await capture("semana-fechada", NavigationStack { TrainerWeekPage(iso: start.iso) }.environment(app).modelContainer(app.container), height: 1_100)
    }

    @Test func pages() async throws {
        let week = F.week()
        let weekPage = written(week, parts: F.weekParts)
        try await capture("semana", WrittenTextView(title: WrittenViewConstants.coachTitle, texts: week.parts.compactMap { weekPage.parts[$0.key] }), height: 320)

        let race = PageSource.race(F.summary(), extra: F.raceFacts)
        let raceParts = [
            "summary": "Você terminou 22 s abaixo da meta. A largada foi mais rápida que o planejado e a subida do meio custou parte dessa folga.",
            "start": "Você saiu mais rápido que a meta e ganhou folga logo no começo.", "middle": "O ritmo caiu até 4:16/km no km 6, na subida.", "end": "Você voltou para o ritmo da meta e segurou o resultado.",
        ]
        let phases = PageSource.phases(F.summary(), climbs: F.raceFacts.climbs)
        try await capture("prova-gemini", RaceTextContent(summary: F.summary(), phases: phases, page: written(race, parts: raceParts)), height: 860)
        try await capture("prova-app", RaceTextContent(summary: F.summary(), phases: phases, page: written(race)), height: 860)

        let cycle = PageSource.cycle(F.cycle, sharing: CyclePageSharing(runs: true, predictions: true, readiness: true))
        let cyclePage = written(cycle, parts: [
            "progress": "Sua previsão de 10 km caiu de 42:30 para 41:38, e a prontidão média foi de 60 para 66.", "execution": "Você chegou a 75 km na maior semana e fez 3 de 4 longões.",
        ])
        try await capture("ciclo", TrainerCycleContent(
            plan: TrainerStoreTests.plan(), review: F.cycle, ended: true, onSuggestion: {}, onOther: {}, texts: cycle.parts.compactMap { cyclePage.parts[$0.key] }
        ), height: 1_700)

        let evolution = PageSource.evolution(F.evolution, history: SharedHistory())
        let topics = [
            SummaryTopic(mark: .standout, title: "Você corre mais rápido com o mesmo esforço.", detail: "O pace na Z2 foi de 5:05/km para 4:57/km no plano."),
            SummaryTopic(mark: .good, title: "O volume subiu sem salto.", detail: "De 58 para 65 km por semana, em média."),
            SummaryTopic(mark: .attention, title: "A força ficou para trás.", detail: "Você fez 1,5 sessão por semana, em média."),
        ]
        func headline(_ content: some View) -> some View {
            VStack(alignment: .leading, spacing: EvolutionSummaryConstants.blockSpacing) {
                DSAnswerHeadline(primary: "Melhor que no início do plano.", secondary: "Você melhorou em 4 de 6 indicadores.")
                content
            }
        }
        try await capture("evolucao-gemini", headline(EvolutionWhyContent(week: F.day, topics: written(evolution, topics: topics).topics)), height: 480)
        try await capture("evolucao-app", headline(EvolutionWhyContent(week: nil, topics: written(evolution).topics)), height: 480)

        let eve = try #require(PageSource.eve(F.eve(), history: SharedHistory()))
        let eveTopics = [
            SummaryTopic(mark: .standout, title: "Segure a largada.", detail: "Faça os 2 primeiros km a 4:12/km, mesmo que pareça fácil."),
            SummaryTopic(mark: .attention, title: "A subida vem no km 6.", detail: "Deixe o ritmo cair até 4:20/km e recupere depois."),
            SummaryTopic(mark: .good, title: "Você chega descansado.", detail: "Nesta semana foram 32 km, contra 65 km na maior. A previsão é 41:50, e a meta é 42:00."),
        ]
        try await capture("vespera-gemini", EveTextContent(isToday: false, topics: written(eve, topics: eveTopics).topics), height: 380)
        try await capture("vespera-app-no-dia", EveTextContent(isToday: true, topics: written(eve).topics), height: 380)
    }

    @Test func workout() async throws {
        let sections = [
            NarrativeSection(kind: .workout, text: "Você correu os 8 tiros de 400 m entre 3:46/km e 3:59/km, com 7 deles no alvo. O quarto foi o mais lento, e o ritmo voltou logo depois."),
            NarrativeSection(kind: .heartRate, text: "A FC média foi de 166 bpm nos tiros. Ela caiu 30 bpm nas recuperações."),
            NarrativeSection(kind: .next, steps: [NarrativePart(title: "Segure o primeiro tiro.", text: "Comece no alvo, sem passar dele."), NarrativePart(title: "Mantenha a recuperação.", text: "Fique perto de 1:15 em todas.")]),
        ].map { WrittenSection(section: $0, source: .gemini) }
        let parts = [
            NarrativePart(title: "Começo, 1 a 3: 3:48/km", text: "Você abriu um pouco acima do alvo."), NarrativePart(title: "Meio, 4 a 6: 3:54/km", text: "O quarto tiro caiu para 3:59/km."),
        ].map { WrittenPart(part: $0, source: .gemini) }
        try await capture("treino-secoes", VStack(alignment: .leading, spacing: DSSpacing.sectionTop) {
            WrittenSectionsView(sections: sections)
            WrittenPartsView(parts: parts)
        }, height: 760)
    }

    @Test func conversation() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = WorkoutChatStore(folder: folder)
        await store.save([
            ChatMessage(role: .user, text: "Meu trote entre os tiros foi rápido demais?"), ChatMessage(role: .assistant, text: "Nas recuperações 3 e 4, sim. A FC não caiu antes do tiro seguinte.", source: .gemini),
            ChatMessage(role: .user, text: "E o último tiro?"), ChatMessage(role: .assistant, text: "Saiu a 3:48/km, dentro do alvo.", source: .apple),
        ], for: 1)
        let context = WorkoutChatContext(title: "Tiros 8 × 400 m", facts: "", blockLines: [], similarLines: [], dayLine: nil, suggestions: ["Por que caiu no fim?"])
        try await capture("conversa", WorkoutChatSheet(activityId: 1, context: context, store: store), height: 760)
        try FileManager.default.removeItem(at: folder)
    }

    private func capture(_ name: String, _ view: some View, height: CGFloat) async throws {
        guard let output = Self.output else { return }
        for (device, width) in [("iphone", 440.0), ("ipad-vertical", 1_192), ("ipad-horizontal", 1_590)] {
            for scheme in [ColorScheme.light, .dark] {
                let content = view
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.vertical, DSSpacing.s4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(BrandColors.background)
                    .environment(\.colorScheme, scheme)
                    .environment(\.horizontalSizeClass, device == "iphone" ? .compact : .regular)
                    .ignoresSafeArea()
                let host = UIHostingController(rootView: content)
                host.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
                let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
                let window = UIWindow(windowScene: scene)
                window.overrideUserInterfaceStyle = host.overrideUserInterfaceStyle
                window.frame = CGRect(x: 0, y: 0, width: width, height: height)
                window.rootViewController = host
                window.makeKeyAndVisible()
                try await Task.sleep(for: .milliseconds(400))
                let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
                try image.pngData()?.write(to: output.appending(path: "\(name)-\(device)-\(scheme == .dark ? "escuro" : "claro").png"))
                window.isHidden = true
            }
        }
    }
}
