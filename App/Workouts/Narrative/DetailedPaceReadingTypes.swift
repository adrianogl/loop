enum DetailedPaceShape: Equatable {
    case steady, recovered, partlyRecovered, settled, faded, built, uneven
}

enum DetailedTargetPlace: CaseIterable {
    case inside, slightlyFaster, faster, slower, heartRateAbove, heartRateBelow, unfinished
}
