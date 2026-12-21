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
        TrainerPlanPageFrame(title: MoreText.notice) {
            if let notice = WeekStartText.notice(model.week.garmin) {
                DSStatusLine(tone: .attention, text: notice.title + MoreText.sentenceEnd + notice.text, actionTitle: WeekStartText.action(model.week.garmin, start: model.week.start)) {
                    Task { await model.week.resolveGarmin() }
                }
            }
            timesSection
            silenceSection
            ForEach(NoticeGroup.allCases, id: \.self) { group in
                DSLaneGroup(title: T.groupTitle(group)) {
                    ForEach(NotificationPreferences.kinds(in: group), id: \.self) { kind in
                        DSLaneToggle(title: T.title(kind), detail: T.detail(kind), isOn: Binding(get: { isOn(kind) }, set: { apply(kind, $0) }))
                    }
                }
                if group == .workoutDay {
                    Text(T.workoutDayFooter).font(.footnote).foregroundStyle(BrandColors.dim)
                }
            }
            emailSection
        }
        .onAppear(perform: load)
        .task { await model.week.checkGarmin() }
    }

    private func timeLane(_ title: String, minutes: Int, enabled: Bool, set: @escaping (Int) -> Void) -> some View {
        DSLane(title: title) {
            DatePicker(title, selection: minutesBinding(minutes, set: set), displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(BrandColors.accent)
                .dsLaneControlAlignment()
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : DSButtonConstants.disabledOpacity)
    }

    private var timesSection: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup(title: T.timesSection, first: true) {
                timeLane(T.minimumTime, minutes: noticeMinimumMinutes, enabled: isOn(.morning)) { noticeMinimumMinutes = $0 }
                timeLane(T.eveTime, minutes: eveMinutes, enabled: isOn(.watchPending)) { applyEve($0) }
            }
            Text(T.timesFooter).font(.footnote).foregroundStyle(BrandColors.dim)
        }
    }

    private var silenceSection: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup(title: T.silenceSection) {
                DSLaneToggle(title: T.silenceToggle, isOn: Binding(get: { silence.enabled }, set: { applySilence(enabled: $0) }))
                timeLane(T.silenceFrom, minutes: silence.start, enabled: silence.enabled) { applySilence(start: $0) }
                timeLane(T.silenceUntil, minutes: silence.end, enabled: silence.enabled) { applySilence(end: $0) }
            }
            Text(T.silenceFooter).font(.footnote).foregroundStyle(BrandColors.dim)
        }
    }

    private var emailSection: some View {
        DSLaneGroup(title: MoreText.emailsSection) {
            DSLaneToggle(title: WeeklyPublishText.emailToggle, detail: T.weeklyEmailDetail(weekday: publishWeekday), isOn: Binding(get: { emailOn }, set: { applyEmail($0) }))
            if emailOn || planEmailOn, WeeklyPublishStore().emailUnverified {
                DSStatusLine(tone: .attention, text: WeeklyPublishText.confirmEmail, actionTitle: AccountConstants.resend) {
                    Task { await model.account.resendVerification() }
                }
                .padding(.bottom, DSSpacing.s2)
            }
            DSLaneToggle(title: T.planEmailToggle, detail: T.planEmailDetail, isOn: Binding(get: { planEmailOn }, set: { applyPlanEmail($0) }))
            DSLane(title: T.accountEmails, detail: T.accountEmailsDetail)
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
        case .watchPending, .planChanges:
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
