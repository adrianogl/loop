import CoreGraphics

enum DSAnswerLevel {
    case page, subpage

    var size: CGFloat {
        switch self {
        case .page: DSAnswerHeadlineConstants.pageSize
        case .subpage: DSAnswerHeadlineConstants.subpageSize
        }
    }
}
