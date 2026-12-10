//
//  Enums.swift
//  iPhone Organiser
//

import SwiftUI

// MARK: - Priority

enum Priority: Int, CaseIterable, Identifiable, Comparable {
    case none = 0
    case low = 1
    case medium = 2
    case high = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .none: return "No priority"
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }

    var shortTitle: String {
        switch self {
        case .none: return "None"
        case .low: return "Low"
        case .medium: return "Med"
        case .high: return "High"
        }
    }

    var symbolName: String {
        switch self {
        case .none: return "minus"
        case .low: return "arrow.down"
        case .medium: return "equal"
        case .high: return "exclamationmark"
        }
    }

    var tint: Color {
        switch self {
        case .none: return Palette.textTertiary
        case .low: return Palette.mint
        case .medium: return Palette.amber
        case .high: return Palette.rose
        }
    }

    static func < (lhs: Priority, rhs: Priority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

// MARK: - Brand logos

/// The logo shown next to a source, so a list of services is quick to scan.
enum BrandLogo {
    case microsoft
    case teams
    case outlook
    case calendar
    case github
    case reminders
    case notion
    case rss
    case school
    case freebuff
    case manual
}

// MARK: - Connectors

enum ConnectorID: String, CaseIterable, Identifiable, Codable {
    case microsoft
    case github
    case reminders
    case notion
    case rss
    case schoolFeed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .microsoft: return "Microsoft 365"
        case .github: return "GitHub"
        case .reminders: return "Apple Reminders"
        case .notion: return "Notion"
        case .rss: return "RSS feeds"
        case .schoolFeed: return "School assignments"
        }
    }

    var shortTitle: String {
        switch self {
        case .microsoft: return "Microsoft"
        case .github: return "GitHub"
        case .reminders: return "Reminders"
        case .notion: return "Notion"
        case .rss: return "RSS"
        case .schoolFeed: return "School"
        }
    }

    var summarises: String {
        switch self {
        case .microsoft: return "Outlook mail, Calendar and Teams"
        case .github: return "Issues, pull requests and notifications"
        case .reminders: return "Your reminders and today's calendar"
        case .notion: return "Pages and database rows you shared"
        case .rss: return "Headlines from feeds you pick"
        case .schoolFeed: return "Deadlines from your school feed"
        }
    }

    var symbolName: String {
        switch self {
        case .microsoft: return "square.grid.2x2.fill"
        case .github: return "chevron.left.forwardslash.chevron.right"
        case .reminders: return "checklist"
        case .notion: return "doc.text.fill"
        case .rss: return "dot.radiowaves.left.and.right"
        case .schoolFeed: return "graduationcap.fill"
        }
    }

    var tint: Color {
        switch self {
        case .microsoft: return Palette.accent
        case .github: return Palette.violet
        case .reminders: return Palette.amber
        case .notion: return Palette.textPrimary
        case .rss: return Palette.mint
        case .schoolFeed: return Palette.rose
        }
    }

    var brand: BrandLogo {
        switch self {
        case .microsoft: return .microsoft
        case .github: return .github
        case .reminders: return .reminders
        case .notion: return .notion
        case .rss: return .rss
        case .schoolFeed: return .school
        }
    }

    var usedOAuth: Bool {
        switch self {
        case .microsoft: return true
        case .github: return true
        case .notion: return false
        case .reminders: return false
        case .rss: return false
        case .schoolFeed: return false
        }
    }

    /// A short line for the connection button.
    var connectionMethod: String {
        switch self {
        case .microsoft: return "Sign in with Microsoft (OAuth, MSAL)"
        case .github: return "Sign in with GitHub (device code)"
        case .reminders: return "Allow access on this iPhone"
        case .notion: return "Paste an integration token"
        case .rss: return "Paste feed URLs"
        case .schoolFeed: return "Paste your feed URL"
        }
    }
}

// MARK: - Inbox sources

enum InboxSource: String, Codable, CaseIterable, Identifiable {
    case outlookMail
    case teams
    case calendar
    case github
    case reminders
    case notion
    case rss
    case schoolFeed
    case freebuff
    case manual

    var id: String { rawValue }

    var title: String {
        switch self {
        case .outlookMail: return "Outlook"
        case .teams: return "Teams"
        case .calendar: return "Calendar"
        case .github: return "GitHub"
        case .reminders: return "Reminders"
        case .notion: return "Notion"
        case .rss: return "RSS"
        case .schoolFeed: return "School"
        case .freebuff: return "Freebuff"
        case .manual: return "Added by you"
        }
    }

    var symbolName: String {
        switch self {
        case .outlookMail: return "envelope.fill"
        case .teams: return "person.2.fill"
        case .calendar: return "calendar"
        case .github: return "chevron.left.forwardslash.chevron.right"
        case .reminders: return "checklist"
        case .notion: return "doc.text.fill"
        case .rss: return "dot.radiowaves.left.and.right"
        case .schoolFeed: return "graduationcap.fill"
        case .freebuff: return "bolt.horizontal.circle.fill"
        case .manual: return "square.and.pencil"
        }
    }

    var tint: Color {
        switch self {
        case .outlookMail: return Color(hex: 0x4C8DFF)
        case .teams: return Color(hex: 0x8B7BFF)
        case .calendar: return Color(hex: 0xFF8A65)
        case .github: return Palette.textPrimary
        case .reminders: return Color(hex: 0xFFB65C)
        case .notion: return Palette.textPrimary
        case .rss: return Color(hex: 0x4BE3C4)
        case .schoolFeed: return Color(hex: 0xFF7B8A)
        case .freebuff: return Color(hex: 0x7A93FF)
        case .manual: return Palette.textSecondary
        }
    }

    var brand: BrandLogo {
        switch self {
        case .outlookMail: return .outlook
        case .teams: return .teams
        case .calendar: return .calendar
        case .github: return .github
        case .reminders: return .reminders
        case .notion: return .notion
        case .rss: return .rss
        case .schoolFeed: return .school
        case .freebuff: return .freebuff
        case .manual: return .manual
        }
    }

    var connector: ConnectorID? {
        switch self {
        case .outlookMail, .teams, .calendar: return .microsoft
        case .github: return .github
        case .reminders: return .reminders
        case .notion: return .notion
        case .rss: return .rss
        case .schoolFeed: return .schoolFeed
        case .freebuff, .manual: return nil
        }
    }
}

// MARK: - Inbox kinds

enum InboxKind: String, Codable, CaseIterable {
    case email
    case chat
    case meeting
    case issue
    case pullRequest
    case notification
    case reminder
    case note
    case article
    case assignment
    case signal

    var label: String {
        switch self {
        case .email: return "Email"
        case .chat: return "Chat"
        case .meeting: return "Event"
        case .issue: return "Issue"
        case .pullRequest: return "Pull request"
        case .notification: return "Notification"
        case .reminder: return "Reminder"
        case .note: return "Note"
        case .article: return "Article"
        case .assignment: return "Assignment"
        case .signal: return "Signal"
        }
    }

    var symbolName: String {
        switch self {
        case .email: return "envelope"
        case .chat: return "bubble.left.and.bubble.right"
        case .meeting: return "calendar"
        case .issue: return "smallcircle.filled.circle"
        case .pullRequest: return "arrow.triangle.pull"
        case .notification: return "bell"
        case .reminder: return "checklist"
        case .note: return "doc.text"
        case .article: return "newspaper"
        case .assignment: return "graduationcap"
        case .signal: return "bolt.horizontal"
        }
    }
}

// MARK: - Tabs

enum AppTab: String, CaseIterable, Identifiable {
    case today
    case inbox
    case tasks
    case focus
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Today"
        case .inbox: return "Inbox"
        case .tasks: return "Tasks"
        case .focus: return "Focus"
        case .settings: return "Settings"
        }
    }

    var symbolName: String {
        switch self {
        case .today: return "sun.horizon"
        case .inbox: return "tray.full"
        case .tasks: return "checkmark.circle"
        case .focus: return "sparkles"
        case .settings: return "slider.horizontal.3"
        }
    }

    var selectedSymbolName: String {
        switch self {
        case .today: return "sun.horizon.fill"
        case .inbox: return "tray.full.fill"
        case .tasks: return "checkmark.circle.fill"
        case .focus: return "sparkles"
        case .settings: return "slider.horizontal.3"
        }
    }
}
