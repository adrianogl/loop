import Storage
import SwiftData
import SwiftUI

struct GarminSettingsPage: View {
    @Environment(AppModel.self) private var model
    @Query private var syncStates: [SyncState]
    @State private var showsKeyHelp = false

    private typealias T = GarminSettingsText

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.garmin) {
            GarminAccountSection(model: model.garminAccount)
            syncSection
            DSLaneGroup(title: MoreText.garminOnWatch) {
                NavigationLink(value: MorePage.garminZones) {
                    DSLane(title: MoreText.garminZonesRow, value: model.garminZones.enabled ? MoreText.garminZonesOn : MoreText.garminZonesOff, color: BrandColors.dim, style: .text, showsChevron: true)
                }
                .buttonStyle(.plain)
                NavigationLink(value: MorePage.garminKey) {
                    DSLane(title: MoreText.garminKeyRow, showsChevron: true) {
                        DSStateBadge(tone: model.hasKey ? .good : .neutral, text: model.hasKey ? MoreText.garminKeySaved : MoreText.garminKeyMissing)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .task { model.garminZones.load(container: model.container) }
        .dsModal(isPresented: $showsKeyHelp) { GarminKeyHelpView() }
    }

    @ViewBuilder
    private var syncSection: some View {
        DSLaneGroup(title: T.syncTitle) {
            if case .running(let progress) = model.syncStatus {
                HStack(alignment: .firstTextBaseline) {
                    Text(T.percent(progress)).font(BrandFonts.number(GarminSettingsText.percentSize)).foregroundStyle(BrandColors.text)
                    Spacer(minLength: DSSpacing.s2)
                    Button(T.cancel) { model.cancelSync() }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent).buttonStyle(.plain)
                        .frame(minHeight: DSLaneConstants.minHeight)
                }
                DSProgressBar(value: progress, color: BrandColors.text)
                Text(T.syncingDetail).font(.caption).foregroundStyle(BrandColors.dim).padding(.vertical, DSSpacing.s2)
            }
            DSLane(title: T.lastSync, value: lastSyncText, color: BrandColors.dim, style: .text)
        }
        if case .failed(let failure) = model.syncStatus {
            FailureView(failure: failure) { showsKeyHelp = true }
        }
        if !model.syncStatus.isRunning {
            Button(T.syncNow) { Task { await model.syncNow(.settings) } }
                .buttonStyle(.ds(.primary))
        }
    }

    private var lastSyncText: String {
        guard let date = syncStates.first?.lastSync else { return T.never }
        return date.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(WorkoutConstants.locale))
    }
}

struct GarminZonesPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.garminZonesRow) {
            GarminZonesSection(model: model.garminZones) {
                Task { await model.garminZones.sync(container: model.container, client: model.garminAccount.client) }
            }
        }
        .task { model.garminZones.load(container: model.container) }
    }
}

struct GarminKeyPage: View {
    @Environment(AppModel.self) private var model
    @State private var pastedKey = ""
    @State private var keyMessage: String?
    @State private var showsKeyHelp = false

    private typealias T = GarminSettingsText

    var body: some View {
        TrainerPlanPageFrame(title: MoreText.garminKeyRow) {
            keySection
            connectionSection
        }
        .dsModal(isPresented: $showsKeyHelp) { GarminKeyHelpView() }
    }

    @ViewBuilder
    private var keySection: some View {
        DSLaneGroup(title: T.keyGroup, first: true) {
            DSLane(title: T.stateRow, detail: model.hasKey ? T.keyStoredShort : nil) {
                DSStateBadge(tone: model.hasKey ? .good : .neutral, text: model.hasKey ? MoreText.garminKeySaved : MoreText.garminKeyMissing)
            }
        }
        DSLaneGroup {
            DSFieldLane(placeholder: T.keyPlaceholder, text: $pastedKey, secure: true)
        }
        Button(T.saveKey) { saveKey() }
            .buttonStyle(.ds(.primary))
            .disabled(pastedKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if let keyMessage {
            DSStatusLine(tone: keyMessage == T.keySaved ? nil : .bad, text: keyMessage)
        }
        Button(GarminKeyHelpConstants.openLink) { showsKeyHelp = true }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(BrandColors.accent)
            .buttonStyle(.plain)
            .frame(minHeight: DSLaneConstants.minHeight)
    }

    @ViewBuilder
    private var connectionSection: some View {
        DSLaneGroup(title: T.connectionTitle) {
            Button { Task { await model.testConnection() } } label: {
                DSLane(title: T.testConnection, tint: BrandColors.accent) { connectionValue }
            }
            .buttonStyle(.plain)
            .disabled(model.connectionStatus == .testing)
        }
        if case .failed(let failure) = model.connectionStatus {
            FailureView(failure: failure) { showsKeyHelp = true }
        }
    }

    @ViewBuilder
    private var connectionValue: some View {
        switch model.connectionStatus {
        case .untested, .failed:
            EmptyView()
        case .testing:
            Text(T.testing).font(.subheadline).foregroundStyle(BrandColors.dim)
        case .connected(let date):
            DSStateBadge(tone: .good, text: T.connectedAt(date))
        }
    }

    private func saveKey() {
        do {
            try model.saveKey(pastedKey)
            pastedKey = ""
            keyMessage = T.keySaved
        } catch {
            keyMessage = T.keyNotSaved(error)
        }
    }
}
