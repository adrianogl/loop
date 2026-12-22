import LoopCore

public func raceBlock(raceDay: Day, today: Day, weeklyKm: [Day: Double]) -> [BlockWeek] {
    let start = raceDay.weekStart.adding(days: -7 * (RaceConstants.blockWeeks - 1))
    return raceWeeks(from: start, through: raceDay.weekStart, today: today, weeklyKm: weeklyKm)
}

public func weeksToRace(raceDay: Day, today: Day, weeklyKm: [Day: Double]) -> [BlockWeek] {
    let raceWeek = raceDay.weekStart
    let blockStart = raceWeek.adding(days: -7 * (RaceConstants.blockWeeks - 1))
    let historyStart = today.weekStart.adding(days: -7 * RaceConstants.historyWeeks)
    return raceWeeks(from: min(blockStart, historyStart), through: raceWeek, today: today, weeklyKm: weeklyKm)
}

private func raceWeeks(from first: Day, through last: Day, today: Day, weeklyKm: [Day: Double]) -> [BlockWeek] {
    let currentWeek = today.weekStart
    let recent = (1...RaceConstants.projectionWeeks).map { weeklyKm[currentWeek.adding(days: -7 * $0)] ?? 0 }
    let projection = mean(recent) ?? 0
    return stride(from: 0, through: first.days(until: last), by: 7).map { offset in
        let start = first.adding(days: offset)
        if start > currentWeek { return BlockWeek(start: start, km: projection, projected: true) }
        return BlockWeek(start: start, km: weeklyKm[start] ?? 0, projected: false)
    }
}
