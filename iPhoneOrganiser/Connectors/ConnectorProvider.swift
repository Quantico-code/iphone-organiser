//
//  ConnectorProvider.swift
//  iPhone Organiser
//

import Foundation

/// One thing a connector brings in, before it becomes an InboxItem.
struct ConnectorPayload: Identifiable {
    let id: UUID
    let title: String
    let summary: String
    let body: String
    let source: InboxSource
    let kind: InboxKind
    let receivedAt: Date
    let author: String
    let linkURL: String?

    init(title: String,
         summary: String = "",
         body: String = "",
         source: InboxSource,
         kind: InboxKind,
         receivedAt: Date = Date(),
         author: String = "",
         linkURL: String? = nil) {
        self.id = UUID()
        self.title = title
        self.summary = summary
        self.body = body
        self.source = source
        self.kind = kind
        self.receivedAt = receivedAt
        self.author = author
        self.linkURL = linkURL
    }
}

/// Everything a connector must do. Kept small so each source is one file.
@MainActor
protocol ConnectorProviding: AnyObject {
    var id: ConnectorID { get }
    /// False when a client ID or token is missing, with a hint for the UI.
    var isConfigured: Bool { get }
    var configurationHint: String? { get }
    /// Returns a short account label, e.g. an email address or a login.
    func connect() async throws -> String?
    func disconnect() async
    func fetchItems() async throws -> [ConnectorPayload]
}

enum ConnectorError: LocalizedError {
    case notConfigured(String)
    case cancelled
    case denied
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured(let hint): return hint
        case .cancelled: return "Sign in was cancelled."
        case .denied: return "Access was not granted."
        case .failed(let message): return message
        }
    }
}

// MARK: - What we read

struct ConnectorInfo {
    let tagline: String
    let reads: [String]
    let doesNotRead: [String]
    let setupSteps: [String]
    let docsURL: URL?
    let tokenKey: String?
}

extension ConnectorID {

    var info: ConnectorInfo {
        switch self {
        case .microsoft:
            return ConnectorInfo(
                tagline: "Outlook mail, Calendar and Teams, through Microsoft Graph.",
                reads: [
                    "Your 20 newest Outlook messages: subject, sender, preview and read state.",
                    "Today's and tomorrow's Calendar events: title, start, end, place.",
                    "Your 15 newest Teams chats and the last message in each."
                ],
                doesNotRead: [
                    "Attachments or message bodies of older mail.",
                    "Calendar events you did not create or accept.",
                    "Files in OneDrive or SharePoint.",
                    "Anyone else's mailbox."
                ],
                setupSteps: [
                    "Create an app registration in Entra ID (portal.azure.com).",
                    "Add the mobile redirect URI msauth.com.lucasowen.iphoneorganiser://auth.",
                    "Add delegated permissions Mail.Read, Calendars.Read, Chat.Read, User.Read.",
                    "Paste the Application (client) ID into Config/AppConfig.swift."
                ],
                docsURL: URL(string: "https://learn.microsoft.com/entra/identity-platform/tutorial-v2-ios"),
                tokenKey: "microsoft.tokens")
        case .github:
            return ConnectorInfo(
                tagline: "Issues, pull requests and notifications from your own repos.",
                reads: [
                    "Issues assigned to you and issues you opened.",
                    "Pull requests waiting for your review.",
                    "Unread notifications from the last 30 days."
                ],
                doesNotRead: [
                    "Repository file contents or commit diffs.",
                    "Private repos you have not granted.",
                    "Your followers or profile data."
                ],
                setupSteps: [
                    "Create a GitHub OAuth app (Settings → Developer settings).",
                    "Tick 'Enable Device Flow'. No client secret is needed.",
                    "Paste the Client ID into Config/AppConfig.swift."
                ],
                docsURL: URL(string: "https://docs.github.com/apps/oauth-apps/building-oauth-apps/authorizing-oauth-apps"),
                tokenKey: "github.token")
        case .reminders:
            return ConnectorInfo(
                tagline: "Apple Reminders and the calendar already on this iPhone.",
                reads: [
                    "Reminders that are not completed.",
                    "Calendar events for today and tomorrow."
                ],
                doesNotRead: [
                    "Notes in reminders.",
                    "Calendars you hide in the Calendar app."
                ],
                setupSteps: [
                    "Tap Connect and allow access when iOS asks.",
                    "Turn on the calendars you want in Settings → Organiser → Calendars."
                ],
                docsURL: URL(string: "https://developer.apple.com/documentation/eventkit"),
                tokenKey: nil)
        case .notion:
            return ConnectorInfo(
                tagline: "Pages and database rows from a Notion integration.",
                reads: [
                    "Titles and last-edited times of pages shared with the integration.",
                    "Database rows shared with the integration."
                ],
                doesNotRead: [
                    "Pages you did not share with the integration.",
                    "Comments or page history."
                ],
                setupSteps: [
                    "Create an internal integration at notion.so/my-integrations.",
                    "Copy the secret, then share the pages you want with the integration.",
                    "Paste the secret here. It is stored in the iPhone Keychain."
                ],
                docsURL: URL(string: "https://developers.notion.com/docs/create-a-notion-integration"),
                tokenKey: "notion.token")
        case .rss:
            return ConnectorInfo(
                tagline: "Headlines from any RSS or Atom feed you pick.",
                reads: [
                    "Titles, summaries and links from the feed files you add.",
                    "Nothing else: a feed is a public file."
                ],
                doesNotRead: [
                    "Any page you have to sign in to.",
                    "Your reading history on the site."
                ],
                setupSteps: [
                    "Add one feed URL per line, for example https://swiftbysundell.com/rss.xml.",
                    "Tap Connect. The app fetches and parses the feeds itself."
                ],
                docsURL: nil,
                tokenKey: nil)
        case .schoolFeed:
            return ConnectorInfo(
                tagline: "Assignment deadlines from your school's feed.",
                reads: [
                    "Assignment titles, course names and due dates from the feed URL.",
                    "Nothing else on the school system."
                ],
                doesNotRead: [
                    "Grades, feedback or your student record.",
                    "Files attached to an assignment."
                ],
                setupSteps: [
                    "Paste the assignments feed URL from your school's portal or VLE.",
                    "The feed must return JSON: a list of objects with title and due.",
                    "See README.md for the exact shape."
                ],
                docsURL: nil,
                tokenKey: nil)
        }
    }
}
