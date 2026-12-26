enum DetailedNarrativePairsConstants {
    static let ordinalWords = ["primeir": 1, "segund": 2, "terceir": 3, "quart": 4, "quint": 5, "sext": 6, "setim": 7, "oitav": 8, "non": 9, "decim": 10]
    static let kilometerNouns: Set<String> = ["km", "quilometro"]
    static let pace = #"(\d+:\d{2})(?: ?/ ?km| por km)\b"#
    static let reference = #"(?:\b(\d+)[ºª°](?: (tiro|repeticao|km|quilometro)\b)?|\b(\#(ordinalWords.keys.sorted().joined(separator: "|")))[oa] (tiro|repeticao|km|quilometro)\b|\bkm (\d+)(?![\dº:]|,\d))"#
    static let join = #"(?:,| e| a| ao| ate)(?: [oa]| n[oa]| d[oa])? "#
    static let link = #"(?: (?:(?:foi|saiu) )?a| (?:ficou )?em|, a|:) "#
    static let context = #"(?:(\b(?:depois|apos|antes|partir|desde|ate)(?: d?[oae])? |\b(?:decim|vigesim)[oa] |/km n[oa] )|(\#(reference)\#(join)))?"#
    static let referenceThenPace = "\(context)\(reference)\(link)\(pace)"
    static let paceThenReference = #"(\bpara |\b(?:decim|vigesim)[oa] )?\#(pace) n[oa] \#(reference)(?!(?:,| e| a| ao| ate) (?:[oa] |n[oa] )?(?:km )?\d+(?![\d:]))"#
}
