enum NoticeTone {
    case neutral, danger, record, race
}

struct NoticeIcon {
    let linkPrefix: String
    let symbol: String
    let tone: NoticeTone
    var brand: BrandService?
}

struct NoticeLiveItems: Equatable {
    var decisions: [NoticeEntry] = []
    var news: [NoticeEntry] = []

    var unreadCount: Int { (decisions + news).filter { !$0.isRead }.count }
}
