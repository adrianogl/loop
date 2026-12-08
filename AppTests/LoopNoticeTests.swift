import Foundation
import Testing
@testable import loop

@MainActor @Suite struct LoopNoticeTests {
    private let calendar = Calendar(identifier: .gregorian)
    private let base = #"{"versao":"1.84.0","build":133,"versao_app":"1.84.0","notas":["Nova"]"#

    private func json(_ loop: String?) -> Data {
        Data((base + (loop.map { #","loop":\#($0)"# } ?? "") + "}").utf8)
    }

    private func date(day: Int, hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func updateModel(_ data: Data, bundleId: String = "dev.aglv.training", scheduler: FakeNotificationScheduler = FakeNotificationScheduler()) -> AppUpdateModel {
        AppUpdateModel(
            defaults: UserDefaults(suiteName: "loop-\(UUID())")!, installed: "1.83.0", bundleId: bundleId, scheduler: scheduler, isEnabled: { true },
            fetch: { _ in data }, url: URL(string: "https://x.dev/versao.json")!, now: { Date(timeIntervalSince1970: 1_800_000_000) }, calendar: calendar
        )
    }

    private func loopModel(defaults: UserDefaults, scheduler: FakeNotificationScheduler, enabled: Bool = true, now: @escaping () -> Date) -> LoopNoticeModel {
        LoopNoticeModel(defaults: defaults, scheduler: scheduler, isEnabled: { enabled }, now: now, calendar: calendar)
    }

    @Test func missingFieldKeepsTheVersionNotice() async {
        let model = updateModel(json(nil))
        await model.refresh()
        #expect(model.loopURL == nil)
        #expect(model.update?.latest == "1.84.0")
        #expect(model.summary.hasUpdate)
    }

    @Test func fieldOffKeepsTheVersionNotice() async {
        let model = updateModel(json(#"{"disponivel":false,"instalar":"https://loop.aglv.dev/instalar"}"#))
        await model.refresh()
        #expect(model.loopURL == nil)
        #expect(model.showsNotice)
    }

    @Test func fieldOnHidesTheVersionNoticeEverywhere() async {
        let scheduler = FakeNotificationScheduler()
        await scheduler.scheduleDaily(id: AppUpdateConstants.notificationId, title: "x", text: "x", link: "x", hour: 8)
        let model = updateModel(json(#"{"disponivel":true,"instalar":"https://loop.aglv.dev/instalar"}"#), scheduler: scheduler)
        await model.refresh()
        #expect(model.loopURL == URL(string: "https://loop.aglv.dev/instalar"))
        #expect(model.update == nil)
        #expect(!model.showsNotice)
        #expect(!model.summary.hasUpdate)
        let bundled = AppVersion.bundledRelease().flatMap { AppVersion.isNewer($0.versao, than: "1.84.0") ? $0.versao_app : nil }
        #expect(model.summary.latest == bundled ?? "1.84.0")
        #expect(await scheduler.daily[AppUpdateConstants.notificationId] == nil)
    }

    private func expectVersionNoticeOnly(_ loop: String, bundleId: String = "dev.aglv.training") async {
        let scheduler = FakeNotificationScheduler()
        let model = updateModel(json(loop), bundleId: bundleId, scheduler: scheduler)
        await model.refresh()
        #expect(model.loopURL == nil)
        #expect(model.update?.latest == "1.84.0")
        #expect(model.showsNotice)
        #expect(model.summary.hasUpdate)
        #expect(await scheduler.daily[AppUpdateConstants.notificationId] != nil)
        let notice = loopModel(defaults: UserDefaults(suiteName: "loop-\(UUID())")!, scheduler: scheduler) { date(day: 13, hour: 15) }
        await notice.syncNotification(available: model.loopURL != nil)
        #expect(await scheduler.scheduled[LoopNoticeConstants.notificationId] == nil)
    }

    @Test func fieldOnWithoutLinkStaysOff() async {
        await expectVersionNoticeOnly(#"{"disponivel":true}"#)
    }

    @Test func newAppIgnoresTheField() async {
        await expectVersionNoticeOnly(#"{"disponivel":true,"instalar":"https://loop.aglv.dev/instalar"}"#, bundleId: "dev.aglv.loop")
    }

    @Test func linkWithoutHttpsAndHostStaysOff() async {
        await expectVersionNoticeOnly(#"{"disponivel":true,"instalar":"loop.aglv.dev/instalar"}"#)
        await expectVersionNoticeOnly(#"{"disponivel":true,"instalar":"http://loop.aglv.dev/instalar"}"#)
        await expectVersionNoticeOnly(#"{"disponivel":true,"instalar":"https:///instalar"}"#)
    }

    @Test func malformedFieldStillDecodesTheRelease() async {
        await expectVersionNoticeOnly("{}")
        await expectVersionNoticeOnly(#"{"instalar":"https://loop.aglv.dev/instalar"}"#)
        await expectVersionNoticeOnly(#"{"disponivel":"true","instalar":"https://loop.aglv.dev/instalar"}"#)
        await expectVersionNoticeOnly("true")
    }

    @Test func notNowHidesTheCardForThreeDays() {
        let defaults = UserDefaults(suiteName: "loop-\(UUID())")!
        var now = date(day: 10, hour: 9)
        let model = loopModel(defaults: defaults, scheduler: FakeNotificationScheduler()) { now }
        #expect(model.showsCard)
        model.dismiss()
        #expect(!model.showsCard)
        now = date(day: 13, hour: 8)
        #expect(!model.showsCard)
        now = date(day: 13, hour: 9)
        #expect(model.showsCard)
        now = date(day: 12, hour: 9)
        let reopened = loopModel(defaults: defaults, scheduler: FakeNotificationScheduler()) { now }
        #expect(!reopened.showsCard)
    }

    @Test func notifiesOnceAtEightTheDayAfter() async {
        let defaults = UserDefaults(suiteName: "loop-\(UUID())")!
        let scheduler = FakeNotificationScheduler()
        var now = date(day: 13, hour: 15)
        let model = loopModel(defaults: defaults, scheduler: scheduler) { now }
        await model.syncNotification(available: true)
        let scheduled = await scheduler.scheduled[LoopNoticeConstants.notificationId]
        #expect(scheduled?.at == date(day: 14, hour: 8))
        #expect(scheduled?.text == "Baixe a versão nova para continuar recebendo atualizações.")
        #expect(await scheduler.headers[LoopNoticeConstants.notificationId]?.title == "O app agora se chama loop")
        #expect(await scheduler.headers[LoopNoticeConstants.notificationId]?.link == "loop://hoje")
        now = date(day: 13, hour: 20)
        await model.syncNotification(available: true)
        #expect(await scheduler.scheduled[LoopNoticeConstants.notificationId]?.at == date(day: 14, hour: 8))
        await scheduler.markDelivered(id: LoopNoticeConstants.notificationId)
        now = date(day: 15, hour: 9)
        await model.syncNotification(available: true)
        #expect(await scheduler.scheduled[LoopNoticeConstants.notificationId] == nil)
        #expect(await scheduler.delivered == [LoopNoticeConstants.notificationId])
    }

    @Test func noNotificationWhenOffOrPreferenceOff() async {
        let scheduler = FakeNotificationScheduler()
        let now = date(day: 13, hour: 15)
        let off = loopModel(defaults: UserDefaults(suiteName: "loop-\(UUID())")!, scheduler: scheduler) { now }
        await off.syncNotification(available: false)
        #expect(await scheduler.scheduled.isEmpty)
        let defaults = UserDefaults(suiteName: "loop-\(UUID())")!
        let muted = loopModel(defaults: defaults, scheduler: scheduler, enabled: false) { now }
        await muted.syncNotification(available: true)
        #expect(await scheduler.scheduled.isEmpty)
        let unmuted = loopModel(defaults: defaults, scheduler: scheduler) { now }
        await unmuted.syncNotification(available: true)
        #expect(await scheduler.scheduled[LoopNoticeConstants.notificationId]?.at == date(day: 14, hour: 8))
        await unmuted.syncNotification(available: false)
        #expect(await scheduler.scheduled.isEmpty)
    }

    @Test func loopNoticeIsAnAppNoticeOnByDefault() {
        let preferences = NotificationPreferences(defaults: UserDefaults(suiteName: "loop-\(UUID())")!)
        #expect(preferences.isEnabled(.loopApp))
        #expect(NotificationPreferences.kinds(in: .account).contains(.loopApp))
        #expect(NotificationPreferences.owns(.loopApp, id: LoopNoticeConstants.notificationId))
    }
}
