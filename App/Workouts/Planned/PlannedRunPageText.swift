enum PlannedRunPageText {
    private typealias C = PlannedRunPageConstants

    static func paceCaption(_ part: String) -> String {
        C.zoneCaptions.values.contains(part) ? "\(C.pace) \(part)" : C.blocksPace
    }
}
