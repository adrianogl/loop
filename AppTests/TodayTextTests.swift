import Foundation
import Testing
import LoopCore
@testable import loop

@Suite struct TodayTextTests {
    private static let date = "domingo, 20 de dezembro"

    @Test func subtitleCarriesTheSyncState() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(TodayText.subtitle(date: Self.date, sync: .idle, isStale: false, now: now) == Self.date)
        #expect(TodayText.subtitle(date: Self.date, sync: .running(progress: 0.42), isStale: false, now: now) == "\(Self.date) · sincronizando 42%")
        #expect(TodayText.subtitle(date: Self.date, sync: .running(progress: 0), isStale: true, now: now) == "\(Self.date) · sincronizando")
        #expect(TodayText.subtitle(date: Self.date, sync: .idle, isStale: true, now: now) == "\(Self.date) · atualizando")
        #expect(TodayText.subtitle(date: Self.date, sync: .finished(now.addingTimeInterval(-20)), isStale: false, now: now) == "\(Self.date) · atualizado agora")
        #expect(TodayText.subtitle(date: Self.date, sync: .failed(.missingKey), isStale: false, now: now) == "\(Self.date) · não sincronizou")
        let older = TodayText.subtitle(date: Self.date, sync: .finished(now.addingTimeInterval(-3_600)), isStale: false, now: now)
        #expect(older.hasPrefix("\(Self.date) · atualizado às "))
    }
}
