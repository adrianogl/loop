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
        case .account:
            MoreForm(title: item.title) {
                AccountSettingsView(model: model.account) {
                    RemoteSyncSection(model: model.remoteSync, part: .sync)
                    if model.account.user?.isAdmin == true {
                        Section {
                            NavigationLink(value: MorePage.invites) {
                                LabeledContent(MoreText.invitesRow, value: InvitesConstants.summary)
                            }
                        }
                    }
                    LocalDataSection()
                }
            }
        case .strava: MoreForm(title: item.title) { StravaSection(model: model.strava) }
        case .mfit: MoreForm(title: item.title) { MFITAccountSection(model: model.mfitAccount) }
        case .claude: MoreForm(title: item.title) { ClaudeSettingsSection(model: model.remoteSync) }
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
            MoreForm(title: MoreText.watchTokenRow) { RemoteSyncSection(model: model.remoteSync, part: .watch) }
        case .invites:
            MoreForm(title: InvitesConstants.title) { InvitesView(account: model.account) }
        }
    }
}

struct MoreForm<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        Form { content.listRowBackground(BrandColors.card) }
            .dsBrandForm()
            .navigationTitle(title)
            .toolbarTitleDisplayMode(.inline)
    }
}

struct LocalDataSection: View {
    @Environment(AppModel.self) private var model
    @State private var confirmsDelete = false
    @State private var deleteMessage: String?

    var body: some View {
        Section {
            Button(LocalDataText.delete, role: .destructive) { confirmsDelete = true }
                .disabled(model.syncStatus.isRunning)
                .confirmationDialog(LocalDataText.confirmTitle, isPresented: $confirmsDelete, titleVisibility: .visible) {
                    Button(LocalDataText.confirm, role: .destructive) { deleteData() }
                    Button(LocalDataText.cancel, role: .cancel) {}
                } message: {
                    Text(LocalDataText.confirmMessage)
                }
            if let deleteMessage {
                Text(deleteMessage).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        } header: {
            DSSectionTitle(LocalDataText.sectionTitle)
        } footer: {
            Text(model.storeError == nil ? MoreText.dataStored : MoreText.dataInMemory)
        }
        if let storeError = model.storeError {
            Section {
                DSNotice(tone: .error, title: MoreText.storeErrorTitle, text: String(format: MoreText.storeErrorFormat, storeError))
            } header: {
                DSSectionTitle(MoreText.storeSectionTitle)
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
