import Foundation
import LoopCore

struct GeminiLedger {
    let defaults: UserDefaults
    let device: String

    private typealias C = GeminiConstants

    var own: GeminiLedgerDocument {
        document(C.ledgerPrefix + device) ?? GeminiLedgerDocument()
    }

    func month(_ now: Date) -> GeminiMonth {
        month(now, through: nil)
    }

    func block(_ use: GeminiUse, worstCase: Int, text: String? = nil, isBackfill: Bool = false, now: Date) -> GeminiBlock? {
        if let text, let block = textBlock(text, before: nil, now: now) { return block }
        return limit(use, adding: worstCase, isBackfill: isBackfill, month: month(now), now: now)
    }

    func reserve(_ use: GeminiUse, micros: Int, text: String?, isBackfill: Bool, now: Date) -> GeminiReservation {
        let reservation = GeminiReservation(
            id: UUID().uuidString, day: GeminiCalendar.day(now).iso, use: use, micros: micros, at: now, text: text, isBackfill: isBackfill
        )
        update { document in
            document.open.append(reservation)
            guard let text else { return }
            document.texts[text] = GeminiTextClaim(count: (document.texts[text]?.count ?? 0) + 1, at: now)
        }
        return reservation
    }

    func conflict(_ reservation: GeminiReservation, now: Date) -> GeminiBlock? {
        if let text = reservation.text, let block = textBlock(text, before: reservation, now: now) { return block }
        return limit(
            reservation.use, adding: reservation.micros, isBackfill: reservation.isBackfill, month: month(now, through: reservation), now: now
        )
    }

    func settle(_ reservation: GeminiReservation, charge: GeminiCharge, now: Date) {
        update { document in
            guard let index = document.open.firstIndex(where: { $0.id == reservation.id }) else { return }
            document.open.remove(at: index)
            switch charge {
            case .none: Self.release(reservation, in: &document)
            case .measured(let micros): Self.record(reservation, micros: micros, isEstimated: false, in: &document)
            case .worstCase: Self.record(reservation, micros: reservation.micros, isEstimated: true, in: &document)
            }
            Self.prune(&document, today: GeminiCalendar.day(now))
        }
    }

    func recover() {
        guard !own.open.isEmpty else { return }
        update { document in
            for reservation in document.open { Self.record(reservation, micros: reservation.micros, isEstimated: true, in: &document) }
            document.open = []
        }
    }

    func spent(since day: String) -> Int {
        documents.reduce(0) { total, document in
            total + document.rows.filter { Self.parts($0.key).day >= day }.values.reduce(0) { $0 + $1.micros }
                + document.open.filter { $0.day >= day }.reduce(0) { $0 + $1.micros }
        }
    }

    private var documents: [GeminiLedgerDocument] {
        defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(C.ledgerPrefix) }.sorted().compactMap(document)
    }

    private func document(_ key: String) -> GeminiLedgerDocument? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(GeminiLedgerDocument.self, from: $0) }
    }

    private func update(_ change: (inout GeminiLedgerDocument) -> Void) {
        var document = own
        change(&document)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(document) else { return }
        defaults.set(data, forKey: C.ledgerPrefix + device)
    }

    private func month(_ now: Date, through limit: GeminiReservation?) -> GeminiMonth {
        let today = GeminiCalendar.day(now).iso
        let prefix = today.prefix(7)
        var month = GeminiMonth()
        for document in documents {
            for (key, row) in document.rows {
                let (day, use) = Self.parts(key)
                guard day.hasPrefix(prefix), let use else { continue }
                month.uses[use, default: GeminiUseTotal()].count += row.count
                month.uses[use, default: GeminiUseTotal()].micros += row.micros
                month.estimated += row.estimated
                if day == today { month.freshToday += row.fresh }
            }
            for reservation in document.open where reservation.day.hasPrefix(prefix) {
                if let limit, !reservation.goesBefore(limit) { continue }
                month.uses[reservation.use, default: GeminiUseTotal()].count += 1
                month.uses[reservation.use, default: GeminiUseTotal()].micros += reservation.micros
                if reservation.day == today, reservation.use.isText, !reservation.isBackfill { month.freshToday += 1 }
            }
        }
        return month
    }

    private func limit(_ use: GeminiUse, adding micros: Int, isBackfill: Bool, month: GeminiMonth, now: Date) -> GeminiBlock? {
        guard use.isText else {
            if month.micros + micros > C.monthlyMicros { return .monthLimit }
            return month[use].micros + micros > C.conversationMonthlyMicros ? .conversationLimit : nil
        }
        if month.texts >= C.monthlyTexts || month.micros + micros > C.monthlyMicros { return .monthLimit }
        guard isBackfill else { return month.freshToday >= C.dailyTexts ? .dayLimit : nil }
        let reserved = GeminiCalendar.reservedForNewRuns(now)
        let average = month.texts > 0 ? month.textMicros / month.texts : C.typicalTextMicros
        let fits = month.texts + 1 + reserved <= C.monthlyTexts && month.micros + micros + reserved * average <= C.monthlyMicros
        return fits ? nil : .backfillLimit
    }

    private func textBlock(_ text: String, before reservation: GeminiReservation?, now: Date) -> GeminiBlock? {
        let others = documents.flatMap(\.open).filter { $0.text == text && $0.id != reservation?.id && now.timeIntervalSince($0.at) < C.inProgressSeconds }
        if others.contains(where: { other in reservation.map(other.goesBefore) ?? true }) { return .inProgress }
        guard reservation == nil else { return nil }
        return documents.reduce(0) { $0 + ($1.texts[text]?.count ?? 0) } >= C.generationsPerText ? .alreadyWritten : nil
    }

    private static func record(_ reservation: GeminiReservation, micros: Int, isEstimated: Bool, in document: inout GeminiLedgerDocument) {
        var row = document.rows[key(reservation)] ?? GeminiLedgerRow()
        row.count += 1
        row.fresh += reservation.use.isText && !reservation.isBackfill ? 1 : 0
        row.micros += micros
        row.estimated += isEstimated ? 1 : 0
        document.rows[key(reservation)] = row
    }

    private static func release(_ reservation: GeminiReservation, in document: inout GeminiLedgerDocument) {
        guard let text = reservation.text, var claim = document.texts[text] else { return }
        claim.count -= 1
        document.texts[text] = claim.count > 0 ? claim : nil
    }

    private static func prune(_ document: inout GeminiLedgerDocument, today: Day) {
        let first = today.adding(days: -C.keptDays).iso
        document.rows = document.rows.filter { parts($0.key).day >= first }
        document.texts = document.texts.filter { GeminiCalendar.day($0.value.at).days(until: today) <= C.keptTextDays }
    }

    private static func key(_ reservation: GeminiReservation) -> String {
        "\(reservation.day)\(C.rowSeparator)\(reservation.use.rawValue)"
    }

    private static func parts(_ key: String) -> (day: String, use: GeminiUse?) {
        let parts = key.split(separator: C.rowSeparator, maxSplits: 1).map(String.init)
        return (parts.first ?? "", parts.count == 2 ? GeminiUse(rawValue: parts[1]) : nil)
    }
}
