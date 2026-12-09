//
//  SchoolFeedConnector.swift
//  iPhone Organiser
//
//  Reads assignment deadlines from a school feed (JSON). Many VLEs can export
//  this, or the school IT team can publish it. Shape is documented in README.md:
//
//  [ { "title": "Biology write-up", "due": "2026-12-14T09:00:00Z",
//      "course": "Year 13 Biology", "url": "https://…" } ]
//

import Foundation

@MainActor
final class SchoolFeedConnector: ConnectorProviding {

    let id = ConnectorID.schoolFeed
    private let urlKey = "school.feed.url"

    var inputURL: String?

    var feedURLString: String? {
        if let input = inputURL?.trimmingCharacters(in: .whitespacesAndNewlines), !input.isEmpty {
            return input
        }
        let stored = UserDefaults.standard.string(forKey: urlKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (stored?.isEmpty == false) ? stored : nil
    }

    var isConfigured: Bool { feedURLString != nil }

    var configurationHint: String? {
        isConfigured ? nil : "Paste your school's assignments feed URL."
    }

    func connect() async throws -> String? {
        guard let raw = feedURLString, let url = URL(string: raw) else {
            throw ConnectorError.notConfigured("Paste your school's assignments feed URL.")
        }
        let assignments = try await fetchAssignments(url: url)
        guard !assignments.isEmpty else {
            throw ConnectorError.failed("The feed answered, but it had no assignments in the expected shape.")
        }
        UserDefaults.standard.set(raw, forKey: urlKey)
        inputURL = nil
        return url.host
    }

    func disconnect() async {
        UserDefaults.standard.removeObject(forKey: urlKey)
        inputURL = nil
    }

    func fetchItems() async throws -> [ConnectorPayload] {
        guard let raw = feedURLString, let url = URL(string: raw) else {
            throw ConnectorError.failed("Paste your school's assignments feed URL.")
        }
        let assignments = try await fetchAssignments(url: url)
        return assignments.prefix(25).map { assignment in
            ConnectorPayload(title: assignment.title,
                             summary: "\(assignment.course ?? "School") · due \(assignment.due.map { DateText.dueLabel(for: $0) } ?? "no date")",
                             body: "",
                             source: .schoolFeed,
                             kind: .assignment,
                             receivedAt: Date(),
                             author: assignment.course ?? "School",
                             linkURL: assignment.link)
        }
    }

    // MARK: - Parsing

    private struct Assignment {
        let title: String
        let course: String?
        let due: Date?
        let link: String?
    }

    private func fetchAssignments(url: URL) async throws -> [Assignment] {
        let (data, response) = try await HTTPClient.request(url,
                                                            headers: ["Accept": "application/json"],
                                                            timeout: 15)
        guard (200..<300).contains(response.statusCode) else {
            throw HTTPError.status(response.statusCode, "The school feed was not found.")
        }

        var array: [[String: Any]] = []
        let json = try? JSONSerialization.jsonObject(with: data)
        if let list = json as? [[String: Any]] {
            array = list
        } else if let object = json as? [String: Any] {
            array = (object["assignments"] as? [[String: Any]])
                ?? (object["items"] as? [[String: Any]])
                ?? []
        }

        return array.compactMap { entry in
            let title = (entry["title"] as? String)
                ?? (entry["name"] as? String)
                ?? (entry["assignment"] as? String)
            guard let title = title, !title.isEmpty else { return nil }

            let rawDue = (entry["due"] as? String)
                ?? (entry["dueDate"] as? String)
                ?? (entry["deadline"] as? String)
            let course = (entry["course"] as? String)
                ?? (entry["subject"] as? String)
                ?? (entry["class"] as? String)

            return Assignment(title: title,
                              course: course,
                              due: rawDue.flatMap { QuickAddParser.parseDue($0) },
                              link: (entry["url"] as? String) ?? (entry["link"] as? String))
        }
    }
}
