//
//  MicrosoftGraphConnector.swift
//  iPhone Organiser
//
//  Reads Outlook mail, Calendar events and Teams chats through Microsoft Graph.
//  Everything is read-only.
//

import Foundation

@MainActor
final class MicrosoftGraphConnector: ConnectorProviding {

    let id = ConnectorID.microsoft
    let auth = MicrosoftAuth()

    /// Filled by the last sync, used by the Today screen.
    private(set) var cachedEvents: [AgendaEvent] = []

    var isConfigured: Bool { AppConfig.Microsoft.isConfigured }

    var configurationHint: String? {
        AppConfig.Microsoft.isConfigured
            ? nil
            : "Paste your Entra app ID below. This one step cannot be skipped: Microsoft needs an app registration before any sign-in."
    }

    // MARK: - Connection

    func connect() async throws -> String? {
        try await auth.signIn()
        let label = (try? await profileLabel()) ?? "Microsoft 365"
        auth.rememberAccount(label)
        return label
    }

    func disconnect() async {
        await auth.signOut()
        cachedEvents = []
    }

    // MARK: - Reading

    func fetchItems() async throws -> [ConnectorPayload] {
        var payloads: [ConnectorPayload] = []
        var errors: [String] = []

        do {
            payloads.append(contentsOf: try await fetchMail())
        } catch {
            errors.append("Mail: \(error.localizedDescription)")
        }
        do {
            payloads.append(contentsOf: try await fetchChats())
        } catch {
            errors.append("Teams: \(error.localizedDescription)")
        }
        do {
            cachedEvents = try await fetchEvents()
        } catch {
            errors.append("Calendar: \(error.localizedDescription)")
        }

        if payloads.isEmpty && !errors.isEmpty {
            throw ConnectorError.failed(errors.joined(separator: "\n"))
        }
        return payloads
    }

    private func profileLabel() async throws -> String {
        struct Profile: Decodable {
            let displayName: String?
            let mail: String?
            let userPrincipalName: String?
        }
        let profile = try await graph(Profile.self, path: "/me", query: [])
        return profile.mail ?? profile.userPrincipalName ?? profile.displayName ?? "Microsoft 365"
    }

    private func fetchMail() async throws -> [ConnectorPayload] {
        struct Message: Decodable {
            struct Address: Decodable {
                struct Email: Decodable {
                    let address: String?
                    let name: String?
                }
                let emailAddress: Email?
            }
            let id: String
            let subject: String?
            let bodyPreview: String?
            let isRead: Bool?
            let receivedDateTime: String?
            let webLink: String?
            let from: Address?
        }
        struct Response: Decodable {
            let value: [Message]
        }

        let response = try await graph(Response.self, path: "/me/messages", query: [
            ("$top", "20"),
            ("$select", "id,subject,bodyPreview,isRead,receivedDateTime,webLink,from"),
            ("$orderby", "receivedDateTime desc")
        ])

        return response.value.map { message in
            let sender = message.from?.emailAddress
            let received = GraphDate.parse(message.receivedDateTime) ?? Date()
            return ConnectorPayload(title: message.subject ?? "(no subject)",
                                    summary: sender.map { "\($0.name ?? $0.address ?? "Unknown") · Outlook" } ?? "Outlook",
                                    body: message.bodyPreview ?? "",
                                    source: .outlookMail,
                                    kind: .email,
                                    receivedAt: received,
                                    author: sender?.name ?? sender?.address ?? "",
                                    linkURL: message.webLink)
        }
    }

    private func fetchChats() async throws -> [ConnectorPayload] {
        struct Chat: Decodable {
            struct Preview: Decodable {
                struct Body: Decodable {
                    let content: String?
                }
                let createdDateTime: String?
                let body: Body?
            }
            let id: String
            let topic: String?
            let lastMessagePreview: Preview?
            let webUrl: String?
        }
        struct Response: Decodable {
            let value: [Chat]
        }

        let response = try await graph(Response.self, path: "/me/chats", query: [
            ("$top", "15"),
            ("$expand", "lastMessagePreview")
        ])

        return response.value.compactMap { chat in
            guard let preview = chat.lastMessagePreview else { return nil }
            let text = Self.cleanHTML(preview.body?.content ?? "")
            guard !text.isEmpty else { return nil }
            return ConnectorPayload(title: chat.topic ?? "Teams chat",
                                    summary: "Teams · latest message",
                                    body: text,
                                    source: .teams,
                                    kind: .chat,
                                    receivedAt: GraphDate.parse(preview.createdDateTime) ?? Date(),
                                    author: "Teams",
                                    linkURL: chat.webUrl)
        }
    }

    private func fetchEvents() async throws -> [AgendaEvent] {
        struct Event: Decodable {
            struct DateTimeZone: Decodable {
                let dateTime: String?
                let timeZone: String?
            }
            struct Place: Decodable {
                let displayName: String?
            }
            let id: String
            let subject: String?
            let start: DateTimeZone?
            let end: DateTimeZone?
            let isAllDay: Bool?
            let location: Place?
        }
        struct Response: Decodable {
            let value: [Event]
        }

        let cal = DateText.calendar
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 2, to: start) ?? start
        let iso = ISO8601DateFormatter()

        let response = try await graph(Response.self, path: "/me/calendarView", query: [
            ("startDateTime", iso.string(from: start)),
            ("endDateTime", iso.string(from: end)),
            ("$top", "30"),
            ("$select", "id,subject,start,end,isAllDay,location"),
            ("$orderby", "start/dateTime")
        ])

        return response.value.compactMap { event in
            guard let startDate = GraphDate.parse(event.start?.dateTime),
                  let endDate = GraphDate.parse(event.end?.dateTime) else { return nil }
            return AgendaEvent(id: UUID(),
                               title: event.subject ?? "Event",
                               start: startDate,
                               end: endDate,
                               sourceLabel: "Outlook Calendar",
                               isAllDay: event.isAllDay ?? false,
                               location: event.location?.displayName)
        }
    }

    // MARK: - Graph helpers

    private func graph<T: Decodable>(_ type: T.Type,
                                     path: String,
                                     query: [(String, String)]) async throws -> T {
        guard let base = URL(string: AppConfig.Microsoft.graphBase + path) else {
            throw HTTPError.badURL
        }
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)
        if !query.isEmpty {
            components?.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
        }
        guard let url = components?.url else { throw HTTPError.badURL }

        let token = try await auth.accessToken()

        do {
            return try await HTTPClient.getJSON(type, url: url, headers: [
                "Authorization": "Bearer \(token)",
                "Accept": "application/json"
            ])
        } catch HTTPError.status(let code, _) where code == 401 {
            // One retry with a fresh token.
            let fresh = try await auth.accessToken(forceRefresh: true)
            return try await HTTPClient.getJSON(type, url: url, headers: [
                "Authorization": "Bearer \(fresh)",
                "Accept": "application/json"
            ])
        }
    }

    static func cleanHTML(_ html: String) -> String {
        var text = html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "&nbsp;", with: " ")
        text = text.replacingOccurrences(of: "&amp;", with: "&")
        text = text.replacingOccurrences(of: "&quot;", with: "\"")
        text = text.replacingOccurrences(of: "&#39;", with: "'")
        return text
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Graph dates

enum GraphDate {

    /// Graph sends "2026-12-09T09:00:00.0000000" with no zone marker.
    static func parse(_ text: String?) -> Date? {
        guard let text = text, !text.isEmpty else { return nil }

        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: text) { return date }

        var cleaned = text
        if let dotIndex = cleaned.firstIndex(of: "."), let plus = cleaned[dotIndex...].firstIndex(where: { $0 == "+" || $0 == "-" || $0 == "Z" }) {
            cleaned = String(cleaned[..<dotIndex]) + String(cleaned[plus...])
        } else if let dotIndex = cleaned.firstIndex(of: ".") {
            cleaned = String(cleaned[..<dotIndex])
        }
        if let zIndex = cleaned.firstIndex(of: "Z"), zIndex != cleaned.startIndex {
            cleaned = String(cleaned[..<zIndex]) + "Z"
        }

        if let date = iso.date(from: cleaned) { return date }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter.date(from: cleaned)
    }
}
