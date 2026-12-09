//
//  InboxItem.swift
//  iPhone Organiser
//

import Foundation
import SwiftUI
import SwiftData

@Model
final class InboxItem {

    @Attribute(.unique) var id: UUID
    var title: String
    var summary: String
    var body: String
    var sourceRaw: String
    var kindRaw: String
    var receivedAt: Date
    var isRead: Bool
    var isArchived: Bool
    var snoozedUntil: Date?
    var linkURL: String?
    var authorName: String
    var isSample: Bool
    var filedTaskID: UUID?

    init(title: String,
         summary: String = "",
         body: String = "",
         source: InboxSource,
         kind: InboxKind,
         receivedAt: Date = Date(),
         isRead: Bool = false,
         authorName: String = "",
         linkURL: String? = nil,
         isSample: Bool = false) {
        self.id = UUID()
        self.title = title
        self.summary = summary
        self.body = body
        self.sourceRaw = source.rawValue
        self.kindRaw = kind.rawValue
        self.receivedAt = receivedAt
        self.isRead = isRead
        self.isArchived = false
        self.snoozedUntil = nil
        self.linkURL = linkURL
        self.authorName = authorName
        self.isSample = isSample
        self.filedTaskID = nil
    }

    var source: InboxSource {
        InboxSource(rawValue: sourceRaw) ?? .manual
    }

    var kind: InboxKind {
        InboxKind(rawValue: kindRaw) ?? .note
    }

    var isSnoozed: Bool {
        guard let snoozedUntil = snoozedUntil else { return false }
        return snoozedUntil > Date()
    }

    var timeLabel: String {
        DateText.relativeShort(for: receivedAt)
    }

    var url: URL? {
        guard let linkURL = linkURL, let url = URL(string: linkURL) else { return nil }
        return url
    }

    /// Items that should appear in the Inbox list right now.
    var isVisibleInInbox: Bool {
        !isArchived && !isSnoozed
    }

    func snooze(until date: Date) {
        snoozedUntil = date
    }

    func archive() {
        isArchived = true
        snoozedUntil = nil
    }
}

// MARK: - Unread summary helpers

extension Array where Element == InboxItem {
    var unreadCount: Int {
        filter { !$0.isRead && $0.isVisibleInInbox }.count
    }

    var worthReading: [InboxItem] {
        filter { !$0.isRead && $0.isVisibleInInbox }
            .sorted { lhs, rhs in
                let leftScore = lhs.readingScore
                let rightScore = rhs.readingScore
                if leftScore == rightScore { return lhs.receivedAt > rhs.receivedAt }
                return leftScore > rightScore
            }
    }
}

extension InboxItem {
    /// A simple, offline "is this worth a look" score.
    var readingScore: Int {
        var score = 0
        switch kind {
        case .email: score += 30
        case .chat: score += 26
        case .issue: score += 22
        case .pullRequest: score += 20
        case .notification: score += 8
        case .assignment: score += 32
        case .reminder: score += 18
        case .note: score += 12
        case .article: score += 10
        case .meeting: score += 14
        case .signal: score += 16
        }
        if title.lowercased().contains("deadline") { score += 14 }
        if summary.lowercased().contains("due") { score += 8 }
        let age = Date().timeIntervalSince(receivedAt)
        if age < 60 * 60 * 6 { score += 12 } else if age > 60 * 60 * 48 { score -= 8 }
        return score
    }
}
