import Foundation

extension String {
    var unbrokenPace: String { replacingOccurrences(of: WrittenViewConstants.perKilometer, with: EvolutionConstants.perKilometerSuffix) }
}
