import LoopCore

extension MFITPauses {
    public func covers(_ day: Day) -> Bool {
        items.contains { pause in pause.start.isoWeekStart <= day && (pause.end.map { day < $0 } ?? true) }
    }

    public func current(on today: Day) -> MFITPause? {
        items.last { pause in pause.start <= today && (pause.end.map { today < $0 } ?? true) }
    }

    public func pausing(from today: Day, until end: Day?) -> MFITPauses {
        guard let current = current(on: today) else { return MFITPauses(items: items + [MFITPause(start: today, end: end)]) }
        return replacing(current, with: MFITPause(start: current.start, end: end))
    }

    public func resuming(on today: Day) -> MFITPauses {
        guard let current = current(on: today) else { return self }
        guard current.start < today else { return MFITPauses(items: items.filter { $0 != current }) }
        return replacing(current, with: MFITPause(start: current.start, end: today))
    }

    private func replacing(_ old: MFITPause, with new: MFITPause) -> MFITPauses {
        MFITPauses(items: items.map { $0 == old ? new : $0 })
    }
}
