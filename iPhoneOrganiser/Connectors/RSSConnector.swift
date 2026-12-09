//
//  RSSConnector.swift
//  iPhone Organiser
//
//  Reads RSS 2.0 and Atom feeds. No account and no server: a feed is a file.
//

import Foundation

@MainActor
final class RSSConnector: ConnectorProviding {

    let id = ConnectorID.rss
    private let feedsKey = "rss.feeds"

    /// Feed URLs typed into the settings sheet.
    var inputFeeds: [String]?

    var feeds: [String] {
        get {
            let stored = UserDefaults.standard.string(forKey: feedsKey) ?? ""
            return stored
                .split(whereSeparator: { $0 == "\n" || $0 == "," })
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
        set {
            UserDefaults.standard.set(newValue.joined(separator: "\n"), forKey: feedsKey)
        }
    }

    var isConfigured: Bool {
        !((inputFeeds ?? []).filter { !$0.isEmpty }).isEmpty || !feeds.isEmpty
    }

    var configurationHint: String? {
        isConfigured ? nil : "Add at least one feed URL."
    }

    func connect() async throws -> String? {
        let candidates = (inputFeeds ?? []).filter { !$0.isEmpty }
        let list = candidates.isEmpty ? feeds : candidates
        guard !list.isEmpty else {
            throw ConnectorError.notConfigured("Add at least one feed URL, one per line.")
        }

        var working: [String] = []
        var failed: [String] = []
        for raw in list {
            guard let url = URL(string: raw), let scheme = url.scheme, scheme.hasPrefix("http") else {
                failed.append("\(raw) is not a web address.")
                continue
            }
            do {
                let entries = try await RSSParser.fetch(url: url)
                if entries.isEmpty {
                    failed.append("\(url.host ?? raw) had no items.")
                } else {
                    working.append(raw)
                }
            } catch {
                failed.append("\(url.host ?? raw) could not be read.")
            }
        }

        guard !working.isEmpty else {
            throw ConnectorError.failed(failed.joined(separator: "\n"))
        }
        feeds = working
        inputFeeds = nil
        return working.count == 1 ? (URL(string: working[0])?.host ?? "1 feed") : "\(working.count) feeds"
    }

    func disconnect() async {
        feeds = []
        inputFeeds = nil
    }

    func fetchItems() async throws -> [ConnectorPayload] {
        let list = feeds
        guard !list.isEmpty else {
            throw ConnectorError.failed("Add a feed URL first.")
        }
        var payloads: [ConnectorPayload] = []
        var errors: [String] = []

        for raw in list {
            guard let url = URL(string: raw) else { continue }
            do {
                let entries = try await RSSParser.fetch(url: url)
                payloads.append(contentsOf: entries.prefix(8).map { entry in
                    ConnectorPayload(title: entry.title,
                                     summary: "\(url.host ?? "Feed") · \(DateText.relativeShort(for: entry.date))",
                                     body: entry.summary,
                                     source: .rss,
                                     kind: .article,
                                     receivedAt: entry.date,
                                     author: url.host ?? "Feed",
                                     linkURL: entry.link)
                })
            } catch {
                errors.append(url.host ?? raw)
            }
        }

        if payloads.isEmpty && !errors.isEmpty {
            throw ConnectorError.failed("These feeds could not be read: \(errors.joined(separator: ", ")).")
        }
        return payloads
    }
}

// MARK: - Parser

struct FeedEntry {
    let title: String
    let link: String?
    let summary: String
    let date: Date
}

enum RSSParser {

    static func fetch(url: URL, timeout: TimeInterval = 15) async throws -> [FeedEntry] {
        let (data, response) = try await HTTPClient.request(url,
                                                            headers: ["Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml"],
                                                            timeout: timeout)
        guard (200..<300).contains(response.statusCode) else {
            throw HTTPError.status(response.statusCode, "The feed was not found.")
        }
        return parse(data: data)
    }

    static func parse(data: Data) -> [FeedEntry] {
        let delegate = FeedXMLDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldProcessNamespaces = false
        _ = parser.parse()
        return delegate.entries
    }
}

private final class FeedXMLDelegate: NSObject, XMLParserDelegate {

    var entries: [FeedEntry] = []

    private var title = ""
    private var link: String?
    private var summary = ""
    private var date: Date?
    private var currentElement = ""
    private var insideEntry = false
    private var buffer = ""

    func parser(_ parser: XMLParser,
                didStartElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName.lowercased()
        buffer = ""

        if currentElement == "item" || currentElement == "entry" {
            insideEntry = true
            title = ""
            link = nil
            summary = ""
            date = nil
        } else if currentElement == "link", insideEntry {
            if let href = attributeDict["href"] {
                link = href
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
    }

    func parser(_ parser: XMLParser,
                didEndElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?) {
        let name = elementName.lowercased()
        let text = buffer.trimmingCharacters(in: .whitespacesAndNewlines)

        if insideEntry {
            switch name {
            case "title":
                if title.isEmpty { title = text }
            case "link":
                if link == nil && !text.isEmpty { link = text }
            case "description", "summary", "content", "encoded":
                if summary.isEmpty { summary = text }
            case "pubdate", "published", "updated", "dc:date":
                if date == nil { date = FeedXMLDelegate.parseDate(text) }
            case "item", "entry":
                insideEntry = false
                if !title.isEmpty {
                    entries.append(FeedEntry(title: title,
                                             link: link,
                                             summary: FeedXMLDelegate.plain(summary),
                                             date: date ?? Date()))
                }
            default:
                break
            }
        }
        buffer = ""
        currentElement = ""
    }

    static func plain(_ text: String) -> String {
        let stripped = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        return stripped
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func parseDate(_ text: String) -> Date? {
        let formats = ["EEE, dd MMM yyyy HH:mm:ss zzz",
                       "EEE, dd MMM yyyy HH:mm:ss Z",
                       "yyyy-MM-dd'T'HH:mm:ssZ",
                       "yyyy-MM-dd'T'HH:mm:ssZZZZZ"]
        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return GraphDate.parse(text)
    }
}
