import Foundation
import RemoteSync
import SwiftUI

enum InvitesText {
    static func removeConfirmation(_ name: String?) -> DSConfirmContent {
        DSConfirmContent(title: String(format: InvitesConstants.removeTitle, name ?? ""), subtitle: InvitesConstants.removeText, confirmTitle: InvitesConstants.removeAction, keepTitle: InvitesConstants.keep, style: .destructive)
    }

    static func deleteConfirmation(_ name: String?) -> DSConfirmContent {
        DSConfirmContent(title: String(format: InvitesConstants.deleteTitle, name ?? ""), subtitle: InvitesConstants.deleteText, confirmTitle: InvitesConstants.deleteConfirm, keepTitle: InvitesConstants.keep, style: .destructive)
    }

    private typealias C = InvitesConstants

    static func day(_ date: Date) -> String {
        date.formatted(.dateTime.day(.twoDigits).month(.twoDigits))
    }

    static func relative(_ date: Date, now: Date = .now) -> String {
        date.formatted(.relative(presentation: .named).locale(Locale(identifier: "pt_BR")))
    }

    static func detail(_ invite: AdminInvite) -> String {
        switch invite.status {
        case .pending: String(format: C.expiresFormat, day(invite.expiresAt))
        case .accepted: String(format: C.acceptedFormat, day(invite.acceptedAt ?? invite.createdAt))
        case .expired: String(format: C.expiredFormat, day(invite.expiresAt))
        case .canceled: String(format: C.canceledFormat, day(invite.createdAt))
        }
    }

    static func downloads(_ invite: AdminInvite) -> String? {
        guard let count = invite.downloads, invite.status != .canceled else { return nil }
        switch count {
        case 0: return C.noDownloads
        case 1: return C.downloadsOne
        default: return String(format: C.downloadsFormat, count)
        }
    }

    static func status(_ status: InviteStatus) -> String {
        switch status {
        case .pending: C.pendingStatus
        case .accepted: C.acceptedStatus
        case .expired: C.expiredStatus
        case .canceled: C.canceledStatus
        }
    }

    static func tone(_ status: InviteStatus) -> DSStateTone {
        switch status {
        case .pending: .attention
        case .accepted: .good
        case .expired, .canceled: .neutral
        }
    }

    static func quoted(_ message: String) -> String { "“\(message)”" }

    static func person(_ user: AdminUser) -> String {
        let seen = user.lastSeenAt.map { String(format: C.seenFormat, relative($0)) } ?? C.neverSeen
        let size = ByteCountFormatter.string(fromByteCount: Int64(user.dataBytes), countStyle: .file)
        return [user.garminConnected ? C.garminOn : C.garminOff, seen, size].joined(separator: " · ")
    }
}
