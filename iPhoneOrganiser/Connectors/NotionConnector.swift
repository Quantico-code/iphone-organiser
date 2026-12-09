//
//  NotionConnector.swift
//  iPhone Organiser
//
//  Uses an internal Notion integration token. The token is stored in the
//  Keychain. Only pages and databases that were shared with the integration
//  can be read.
//

import Foundation

@MainActor
final class NotionConnector: ConnectorProviding {

    let id = ConnectorID.notion
    private let tokenKey = "notion.token"

    /// Set by the settings sheet before calling connect().
    var inputToken: String?

    var isConfigured: Bool {
        (inputToken?.isEmpty == false) || KeychainStore.read(tokenKey) != nil
    }

    var configurationHint: String? {
        isConfigured ? nil : "Paste your Notion integration token first."
    }

    func connect() async throws -> String? {
        let token = (inputToken?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? KeychainStore.read(tokenKey)
        guard let token = token else {
            throw ConnectorError.notConfigured("Paste your Notion integration token first.")
        }

        let results = try await search(token: token)
        guard !results.isEmpty else {
            throw ConnectorError.failed("The token works, but no pages are shared with it. Share a page with the integration in Notion first.")
        }
        KeychainStore.save(token, for: tokenKey)
        inputToken = nil
        return "\(results.count) pages shared"
    }

    func disconnect() async {
        KeychainStore.delete(tokenKey)
        inputToken = nil
    }

    // MARK: - Reading

    private func search(token: String) async throws -> [[String: Any]] {
        guard let url = URL(string: "https://api.notion.com/v1/search") else { throw HTTPError.badURL }
        let body: [String: Any] = [
            "page_size": 25,
            "sort": ["direction": "descending", "timestamp": "last_edited_time"]
        ]
        let data = try JSONSerialization.data(withJSONObject: body)
        let (responseData, response) = try await HTTPClient.request(url,
                                                                   method: "POST",
                                                                   headers: [
                                                                       "Authorization": "Bearer \(token)",
                                                                       "Notion-Version": "2022-06-28",
                                                                       "Content-Type": "application/json"
                                                                   ],
                                                                   body: data)
        guard (200..<300).contains(response.statusCode) else {
            let text = String(data: responseData, encoding: .utf8) ?? ""
            throw HTTPError.status(response.statusCode, String(text.prefix(200)))
        }
        let json = try? JSONSerialization.jsonObject(with: responseData) as? [String: Any]
        let results = json?["results"] as? [[String: Any]]
        return results ?? []
    }

    func fetchItems() async throws -> [ConnectorPayload] {
        guard let token = KeychainStore.read(tokenKey) else {
            throw ConnectorError.failed("Sign in with Notion first.")
        }
        let results = try await search(token: token)

        return results.prefix(20).map { page in
            let title = NotionConnector.title(of: page)
            let edited = (page["last_edited_time"] as? String).flatMap { GraphDate.parse($0) } ?? Date()
            let object = page["object"] as? String ?? "page"
            return ConnectorPayload(title: title,
                                    summary: "Notion · \(object) edited \(DateText.relativeShort(for: edited))",
                                    body: "",
                                    source: .notion,
                                    kind: .note,
                                    receivedAt: edited,
                                    author: "Notion",
                                    linkURL: page["url"] as? String)
        }
    }

    /// Notion puts the title inside a properties dictionary with a type name.
    static func title(of page: [String: Any]) -> String {
        if let properties = page["properties"] as? [String: Any] {
            for (_, value) in properties {
                guard let value = value as? [String: Any] else { continue }
                if let titleArray = value["title"] as? [[String: Any]] {
                    let text = titleArray.compactMap { element -> String? in
                        if let plain = element["plain_text"] as? String { return plain }
                        if let textObject = element["text"] as? [String: Any] {
                            return textObject["content"] as? String
                        }
                        return nil
                    }.joined()
                    if !text.isEmpty { return text }
                }
            }
        }
        if let title = page["title"] as? [[String: Any]] {
            let text = title.compactMap { $0["plain_text"] as? String }.joined()
            if !text.isEmpty { return text }
        }
        return "Untitled Notion page"
    }
}
