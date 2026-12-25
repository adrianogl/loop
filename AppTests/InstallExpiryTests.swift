import Foundation
import SwiftUI
import Testing
@testable import loop

@MainActor @Suite struct InstallExpiryTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return calendar
    }

    private func date(_ iso: String) -> Date { try! Date(iso, strategy: .iso8601) }

    private let expiry = try! Date("2026-11-26T16:21:07Z", strategy: .iso8601)

    @Test func readsTheExpirationInsideTheSignedProfile() {
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>ExpirationDate</key><date>2026-11-26T16:21:07Z</date><key>Name</key><string>x</string></dict></plist>
        """
        var data = Data([0x30, 0x82, 0x01, 0xFF, 0x00])
        data.append(Data(plist.utf8))
        data.append(Data([0x00, 0xA0, 0x82]))
        #expect(ProvisioningProfile.expiration(in: data) == expiry)
        #expect(ProvisioningProfile.expiration(in: Data("sem plist".utf8)) == nil)
    }

    @Test func showsTheNoticeOnTheLastTwoDays() {
        let model = { (now: String) in InstallExpiryModel(expiry: self.expiry, scheduler: FakeNotificationScheduler(), now: { self.date(now) }, calendar: self.calendar) }
        #expect(!model("2026-11-24T15:00:00Z").showsNotice)
        #expect(model("2026-11-25T11:00:00Z").showsNotice)
        #expect(model("2026-11-24T15:00:00Z").notice == nil)
        #expect(model("2026-11-25T11:00:00Z").notice == InstallExpiryNotice(title: "O app vence amanhã às 13:21", detail: "Conecte a um Wi-Fi para renovar", isLastDay: false))
        #expect(model("2026-11-26T11:00:00Z").notice == InstallExpiryNotice(title: "O app vence hoje às 13:21", detail: "Depois disso ele não abre até renovar", isLastDay: true))
        #expect(!model("2026-11-26T17:00:00Z").showsNotice)
        #expect(model("2026-11-26T17:00:00Z").notice == nil)
    }

    @Test func noProfileMeansNoNotice() async {
        let scheduler = FakeNotificationScheduler()
        let model = InstallExpiryModel(expiry: nil, scheduler: scheduler, now: { .now }, calendar: calendar)
        #expect(!model.showsNotice)
        await model.refresh()
        #expect(await scheduler.scheduled.isEmpty)
    }

    @Test func schedulesEightAMOnTheDayBeforeAndOnTheLastDay() async {
        let scheduler = FakeNotificationScheduler()
        let model = InstallExpiryModel(expiry: expiry, source: .mac, device: "iPhone", scheduler: scheduler, now: { self.date("2026-11-20T15:00:00Z") }, calendar: calendar)
        await model.refresh()
        let scheduled = await scheduler.scheduled
        #expect(scheduled["install-expiry-1"]?.at == date("2026-11-25T11:00:00Z"))
        #expect(scheduled["install-expiry-0"]?.at == date("2026-11-26T11:00:00Z"))
        #expect(scheduled["install-expiry-1"]?.text == "Deixe o iPhone desbloqueado em um Wi-Fi para renovar. Longe do Mac, ligue também o Tailscale.")
        #expect(await scheduler.headers["install-expiry-0"]?.title == "O loop vence hoje às 13:21")
        #expect(scheduled["install-expiry-0"]?.text == "Depois disso ele não abre até renovar. Seus dados ficam.")
    }

    @Test func reinstallMovesTheNotifications() async {
        let scheduler = FakeNotificationScheduler()
        await InstallExpiryModel(expiry: expiry, scheduler: scheduler, now: { self.date("2026-11-25T15:00:00Z") }, calendar: calendar).refresh()
        #expect(await scheduler.scheduled["install-expiry-0"] != nil)
        let renewed = date("2026-12-01T16:00:00Z")
        await InstallExpiryModel(expiry: renewed, scheduler: scheduler, now: { self.date("2026-11-25T15:30:00Z") }, calendar: calendar).refresh()
        #expect(await scheduler.scheduled["install-expiry-0"]?.at == date("2026-12-01T11:00:00Z"))
        #expect(await scheduler.scheduled["install-expiry-1"]?.at == date("2026-11-30T11:00:00Z"))
    }

    @Test func pageTellsTheConnectionAndTheDate() {
        let wifi = { (connection: InstallConnection?) in InstallExpiryText.steps(source: .mac, connection: connection, device: "iPad")[0] }
        #expect(wifi(.cellular).mark == .attention)
        #expect(wifi(.cellular).detail == "Você está na rede móvel. Entre em um Wi-Fi. Longe do Mac, ligue também o Tailscale.")
        #expect(wifi(.offline).mark == .attention)
        #expect(wifi(.wifi).mark == .neutral)
        #expect(wifi(nil).detail == "Entre em um Wi-Fi. Longe do Mac, ligue também o Tailscale.")
        #expect(InstallExpiryText.headlineDate(expiry: expiry, calendar: calendar) == "qui., 26/11, às 13:21.")
    }

    @Test func inviteInstallsRenewThroughSideloadly() {
        let model = InstallExpiryModel(
            expiry: expiry, source: .invite, scheduler: FakeNotificationScheduler(), now: { self.date("2026-11-25T11:00:00Z") }, calendar: calendar
        )
        #expect(model.notice?.detail == "Conecte ao computador para renovar")
        let steps = InstallExpiryText.steps(source: .invite, connection: .cellular, device: "iPhone")
        #expect(steps.map(\.title) == ["Conecte o iPhone ao computador", "Instale de novo pelo Sideloadly", "Seus dados ficam"])
        #expect(InstallExpiryText.notification(daysLeft: 1, source: .invite, device: "iPhone") == "Conecte o iPhone ao computador e renove pelo Sideloadly.")
    }
}
