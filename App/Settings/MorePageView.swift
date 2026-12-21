import SwiftUI

struct MorePageView: View {
    @Environment(AppModel.self) private var model
    let item: MoreItem

    var body: some View {
        switch item {
        case .run: TrainerRunPage()
        case .strength: TrainerStrengthPage()
        case .courses: CourseListView()
        case .history: TrainerHistoryPage()
        case .watch: TrainerWatchPage()
        case .garmin: GarminSettingsPage()
        case .notice: MoreNoticePage()
        case .appearance: MoreAppearancePage()
        case .week: MoreWeekPage()
        case .about: MoreAboutPage()
        case .account: AccountSettingsView()
        case .strava: TrainerPlanPageFrame(title: item.title) { StravaSection(model: model.strava) }
        case .mfit: TrainerPlanPageFrame(title: item.title) { MFITAccountSection(model: model.mfitAccount) }
        case .claude: TrainerPlanPageFrame(title: item.title) { ClaudeSettingsSection(model: model.remoteSync) }
        }
    }
}

struct MoreSubpageView: View {
    @Environment(AppModel.self) private var model
    let page: MorePage

    var body: some View {
        switch page {
        case .garminZones: GarminZonesPage()
        case .garminKey: GarminKeyPage()
        case .watchToken:
            TrainerPlanPageFrame(title: MoreText.watchTokenRow) { RemoteSyncSection(model: model.remoteSync, part: .watch) }
        case .invites:
            InvitesView(account: model.account)
        case .license: MoreLicensePage()
        }
    }
}

struct LocalDataSection: View {
    @Environment(AppModel.self) private var model
    @State private var confirmsDelete = false
    @State private var deleteMessage: String?

    var body: some View {
        DSLaneGroup(title: LocalDataText.sectionTitle) {
            DSLane(title: LocalDataText.dataRow, value: model.storeError == nil ? MoreText.dataStored : MoreText.dataInMemory, color: BrandColors.dim, style: .text)
            DSLaneAction(title: LocalDataText.delete, role: .destructive) { confirmsDelete = true }
            .disabled(model.syncStatus.isRunning)
            .confirmationDialog(LocalDataText.confirmTitle, isPresented: $confirmsDelete, titleVisibility: .visible) {
                Button(LocalDataText.confirm, role: .destructive) { deleteData() }
                Button(LocalDataText.cancel, role: .cancel) {}
            } message: {
                Text(LocalDataText.confirmMessage)
            }
        }
        if let deleteMessage {
            DSStatusLine(tone: nil, text: deleteMessage)
        }
        if let storeError = model.storeError {
            DSLaneGroup(title: MoreText.storeSectionTitle) {
                DSStatusLine(tone: .bad, text: MoreText.storeErrorTitle + MoreText.sentenceEnd + String(format: MoreText.storeErrorFormat, storeError))
                    .padding(.vertical, DSSpacing.s2)
            }
        }
    }

    private func deleteData() {
        Task {
            do {
                try await model.deleteLocalData()
                deleteMessage = LocalDataText.deleted
            } catch {
                deleteMessage = LocalDataText.failed(error)
            }
        }
    }
}
