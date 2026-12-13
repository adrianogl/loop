import SwiftUI
import UserNotifications

struct MoreNoticePage: View {
    @Environment(AppModel.self) private var model
    @AppStorage(BackgroundConstants.noticeMinimumMinutesDefaultsKey) private var noticeMinimumMinutes = BackgroundConstants.defaultMinimumMinutes
    @State private var enabled: [NoticeKind: Bool] = [:]
    @State private var emailOn = WeeklyEmailPreference().isEnabled
    @State private var planEmailOn = NotificationPreferences().planChangeEmail
    @State private var eveMinutes = NotificationPreferences().eveMinutes
    @State private var silence = NotificationPreferences().nightSilence

    private typealias T = MoreNoticeText

    var body: some View {
        MoreForm(title: MoreText.notice) {
            if let notice = WeekStartText.notice(model.week.garmin) {
                Section {
                    DSNotice(tone: .attention, title: notice.title, text: notice.text) {
                        Button(WeekStartText.action(model.week.garmin, start: model.week.start)) { Task { await model.week.resolveGarmin() } }
                            .buttonStyle(DSButtonStyle(role: .text))
                    }
                    .dsCardRow()
                }
            }
            timesSection
            silenceSection
            ForEach(NoticeGroup.allCases, id: \.self) { group in
                Section {
                    ForEach(NotificationPreferences.kinds(in: group), id: \.self) { kind in
                        toggle(kind)
                    }
                } header: {
                    DSSectionTitle(T.groupTitle(group))
                } footer: {
                    if group == .workoutDay { Text(T.workoutDayFooter) }
                }
            }
            emailSection
        }
        .onAppear(perform: load)
        .task { await model.week.checkGarmin() }
    }

    private func toggle(_ kind: NoticeKind) -> some View {
        Toggle(isOn: Binding(get: { isOn(kind) }, set: { apply(kind, $0) })) {
            label(T.title(kind), detail: T.detail(kind))
        }
    }

    private func label(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var timesSection: some View {
        Section {
            DatePicker(T.minimumTime, selection: minutesBinding(noticeMinimumMinutes) { noticeMinimumMinutes = $0 }, displayedComponents: .hourAndMinute)
                .disabled(!isOn(.morning))
            DatePicker(T.eveTime, selection: minutesBinding(eveMinutes) { applyEve($0) }, displayedComponents: .hourAndMinute)
                .disabled(!isOn(.longHeat) && !isOn(.watchPending))
        } header: {
            DSSectionTitle(T.timesSection)
        } footer: {
            Text(T.timesFooter)
        }
    }

    private var silenceSection: some View {
        Section {
            Toggle(T.silenceToggle, isOn: Binding(get: { silence.enabled }, set: { applySilence(enabled: $0) }))
            DatePicker(T.silenceFrom, selection: minutesBinding(silence.start) { applySilence(start: $0) }, displayedComponents: .hourAndMinute)
                .disabled(!silence.enabled)
            DatePicker(T.silenceUntil, selection: minutesBinding(silence.end) { applySilence(end: $0) }, displayedComponents: .hourAndMinute)
                .disabled(!silence.enabled)
        } header: {
            DSSectionTitle(T.silenceSection)
        } footer: {
            Text(T.silenceFooter)
        }
    }

    private var emailSection: some View {
        Section {
            Toggle(isOn: Binding(get: { emailOn }, set: { applyEmail($0) })) {
                label(WeeklyPublishText.emailToggle, detail: T.weeklyEmailDetail(weekday: publishWeekday))
            }
            if emailOn || planEmailOn, WeeklyPublishStore().emailUnverified {
                HStack(spacing: 8) {
                    Text(WeeklyPublishText.confirmEmail).font(.caption).foregroundStyle(BrandColors.attention)
                    Spacer(minLength: 6)
                    Button(AccountConstants.resend) { Task { await model.account.resendVerification() } }
                        .font(.caption.weight(.semibold)).buttonStyle(.borderless)
                }
            }
            Toggle(isOn: Binding(get: { planEmailOn }, set: { applyPlanEmail($0) })) {
                label(T.planEmailToggle, detail: T.planEmailDetail)
            }
            label(T.accountEmails, detail: T.accountEmailsDetail)
        } header: {
            DSSectionTitle(MoreText.emailsSection)
        }
    }

    private var publishWeekday: Int {
        let week = model.trainer.currentDay.weekStart
        return WeeklyPublishRule.anchor(closed: week, lastRun: model.trainer.publishLastRun(closed: week)).day.isoWeekday
    }

    private func minutesBinding(_ minutes: Int, set: @escaping (Int) -> Void) -> Binding<Date> {
        Binding {
            Calendar.current.date(byAdding: .minute, value: minutes, to: Calendar.current.startOfDay(for: .now)) ?? .now
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            set((components.hour ?? 0) * BackgroundConstants.minutesPerHour + (components.minute ?? 0))
        }
    }

    private func applyEve(_ minutes: Int) {
        NotificationPreferences().setEveMinutes(minutes)
        eveMinutes = minutes
        model.trainer.scheduleNoticeRefresh()
        model.remoteSync.scheduleSync()
    }

    private func applySilence(enabled: Bool? = nil, start: Int? = nil, end: Int? = nil) {
        var next = silence
        if let enabled { next.enabled = enabled }
        if let start { next.start = start }
        if let end { next.end = end }
        NotificationPreferences().setNightSilence(next)
        silence = next
        model.trainer.scheduleNoticeRefresh()
        model.remoteSync.scheduleSync()
    }

    private func isOn(_ kind: NoticeKind) -> Bool {
        enabled[kind] ?? NotificationPreferences().isEnabled(kind)
    }

    private func load() {
        let preferences = NotificationPreferences()
        enabled = Dictionary(uniqueKeysWithValues: NoticeKind.allCases.map { ($0, preferences.isEnabled($0)) })
        emailOn = WeeklyEmailPreference().isEnabled
        planEmailOn = preferences.planChangeEmail
        eveMinutes = preferences.eveMinutes
        silence = preferences.nightSilence
    }

    private func apply(_ kind: NoticeKind, _ on: Bool) {
        NotificationPreferences().set(kind, on)
        enabled[kind] = on
        Task {
            if on {
                await UserNotificationScheduler.requestAuthorization()
            } else {
                await cancelPending(kind)
            }
            await refresh(kind, on: on)
        }
    }

    private func cancelPending(_ kind: NoticeKind) async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.pendingNotificationRequests().map(\.identifier).filter { NotificationPreferences.owns(kind, id: $0) }
        guard !ids.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        let inbox = NoticeInboxStore()
        ids.forEach(inbox.removePending)
    }

    private func refresh(_ kind: NoticeKind, on: Bool) async {
        switch kind {
        case .morning, .missingNight:
            await model.missingNight.update(hasNightData: model.todayReadinessComplete, now: .now)
        case .workoutFinish:
            guard on else { return WorkoutFinishNotifier.shared.stop() }
            await WorkoutFinishNotifier.shared.requestAccess()
            WorkoutFinishNotifier.shared.start(model: model)
        case .longHeat, .watchPending, .planChanges:
            model.trainer.scheduleNoticeRefresh()
        case .appVersion:
            await model.appUpdate.syncNotification()
        case .loopApp:
            await model.loopNotice.syncNotification(available: model.appUpdate.loopURL != nil)
        case .installExpiry:
            await model.installExpiry.refresh()
        default:
            break
        }
    }

    private func applyEmail(_ on: Bool) {
        WeeklyEmailPreference().set(on)
        emailOn = on
        model.remoteSync.scheduleSync()
    }

    private func applyPlanEmail(_ on: Bool) {
        NotificationPreferences().setPlanChangeEmail(on)
        planEmailOn = on
        model.remoteSync.scheduleSync()
    }
}
