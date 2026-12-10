//
//  FreebuffBridge.swift
//  iPhone Organiser
//
//  Talks to a small local bridge on the Mac, so Freebuff can push items into
//  the app. See README.md → "Freebuff orchestration" for the protocol.
//
//  The app works fully without the bridge. This file only adds items.
//

import Foundation
import SwiftData

// MARK: - Wire format

struct BridgeItem: Decodable, Identifiable {
    let id: UUID
    let title: String
    let body: String
    let source: String
    let kind: InboxKind
    let due: Date?
    let url: String?

    private enum CodingKeys: String, CodingKey {
        case id, title, body, source, kind, due, url, link
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawID = try container.decodeIfPresent(String.self, forKey: .id)
        id = rawID.flatMap(UUID.init(uuidString:)) ?? UUID()
        title = try container.decode(String.self, forKey: .title)
        body = try container.decodeIfPresent(String.self, forKey: .body) ?? ""
        source = try container.decodeIfPresent(String.self, forKey: .source) ?? "freebuff"
        let rawKind = try container.decodeIfPresent(String.self, forKey: .kind) ?? ""
        kind = InboxKind(rawValue: rawKind) ?? .signal
        let rawDue = try container.decodeIfPresent(String.self, forKey: .due)
        due = rawDue.flatMap { BridgeItem.parseDate($0) }
        let rawURL = try container.decodeIfPresent(String.self, forKey: .url)
        let rawLink = try container.decodeIfPresent(String.self, forKey: .link)
        url = rawURL ?? rawLink
    }

    static func parseDate(_ text: String) -> Date? {
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: text) { return date }
        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = isoFractional.date(from: text) { return date }
        return DateText.parseDate(text)
    }
}

struct BridgeHealth: Decodable {
    let status: String?
    let name: String?
    let queued: Int?
    let items: Int?

    var isOK: Bool {
        (status ?? "ok").lowercased() == "ok"
    }
}

private struct BridgeItemsWrapper: Decodable {
    let items: [BridgeItem]
}

// MARK: - Bridge client

@MainActor
final class FreebuffBridge: ObservableObject {

    enum Status: Equatable {
        case unknown
        case checking
        case reachable(queued: Int)
        case unreachable(String)

        var isReachable: Bool {
            if case .reachable = self { return true }
            return false
        }

        var label: String {
            switch self {
            case .unknown: return "Not checked yet"
            case .checking: return "Checking…"
            case .reachable(let queued):
                if queued > 0 { return "Reachable · \(queued) waiting" }
                return "Reachable"
            case .unreachable: return "Not reachable"
            }
        }
    }

    @Published private(set) var status: Status = .unknown
    @Published private(set) var lastChecked: Date?
    @Published private(set) var lastPulled: Date?
    @Published private(set) var pulledCount: Int = 0

    @Published var baseURLString: String {
        didSet {
            UserDefaults.standard.set(baseURLString, forKey: AppConfig.Storage.bridgeURLKey)
        }
    }

    init() {
        let stored = UserDefaults.standard.string(forKey: AppConfig.Storage.bridgeURLKey)
        baseURLString = stored ?? AppConfig.Bridge.defaultBaseURL
    }

    var baseURL: URL? {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
    }

    func resetToDefault() {
        baseURLString = AppConfig.Bridge.defaultBaseURL
    }

    /// Tries the usual names for this Mac and keeps the first one that answers.
    /// Returns true when a bridge was found.
    @discardableResult
    func findMac() async -> Bool {
        status = .checking
        for candidate in AppConfig.Bridge.candidates {
            guard let base = URL(string: candidate) else { continue }
            let url = base.appendingPathComponent(relativePath: AppConfig.Bridge.healthPath)
            if let health = try? await HTTPClient.getJSON(BridgeHealth.self,
                                                          url: url,
                                                          headers: ["Accept": "application/json"],
                                                          timeout: 2) {
                baseURLString = candidate
                status = .reachable(queued: health.queued ?? health.items ?? 0)
                lastChecked = Date()
                Haptics.play(.success)
                return true
            }
        }
        status = .unreachable("No bridge found. Is the Mac awake and the bridge running?")
        lastChecked = Date()
        Haptics.play(.warning)
        return false
    }

    func refreshStatus() async {
        guard let base = baseURL else {
            status = .unreachable("Add your Mac's address first.")
            return
        }
        status = .checking
        do {
            let url = base.appendingPathComponent(relativePath: AppConfig.Bridge.healthPath)
            let health = try await HTTPClient.getJSON(BridgeHealth.self,
                                                      url: url,
                                                      headers: ["Accept": "application/json"],
                                                      timeout: 4)
            guard health.isOK else {
                status = .unreachable("The bridge answered, but is not ready.")
                lastChecked = Date()
                return
            }
            status = .reachable(queued: health.queued ?? health.items ?? 0)
            lastChecked = Date()
        } catch let error as HTTPError {
            status = .unreachable(error.friendlyMessage)
            lastChecked = Date()
        } catch {
            status = .unreachable("The bridge could not be reached.")
            lastChecked = Date()
        }
    }

    /// Pulls waiting items into the Inbox. Returns how many arrived.
    @discardableResult
    func pull(context: ModelContext) async -> Int {
        guard let base = baseURL else { return 0 }
        let url = base.appendingPathComponent(relativePath: AppConfig.Bridge.itemsPath)
        do {
            let (data, response) = try await HTTPClient.request(url,
                                                                headers: ["Accept": "application/json"],
                                                                timeout: 8)
            guard (200..<300).contains(response.statusCode) else {
                status = .unreachable("The bridge answered \(response.statusCode).")
                return 0
            }
            let items: [BridgeItem]
            if let wrapper = try? JSONDecoder().decode(BridgeItemsWrapper.self, from: data) {
                items = wrapper.items
            } else if let array = try? JSONDecoder().decode([BridgeItem].self, from: data) {
                items = array
            } else {
                status = .unreachable("The bridge sent items in a format the app does not know.")
                return 0
            }
            var added = 0
            for item in items {
                let existed = InboxService.existingDuplicate(title: item.title,
                                                             source: .freebuff,
                                                             context: context)
                if existed == nil {
                    InboxService.addInboxItem(title: item.title,
                                              summary: item.source.capitalisedFirst + " · pushed by Freebuff",
                                              body: item.body,
                                              source: .freebuff,
                                              kind: item.kind,
                                              author: "Freebuff",
                                              linkURL: item.url,
                                              context: context)
                    added += 1
                }
            }
            pulledCount = added
            lastPulled = Date()
            status = .reachable(queued: 0)
            Haptics.play(added > 0 ? .success : .soft)
            return added
        } catch let error as HTTPError {
            status = .unreachable(error.friendlyMessage)
            return 0
        } catch {
            status = .unreachable("The bridge could not be reached.")
            return 0
        }
    }
}

private extension URL {
    func appendingPathComponent(relativePath: String) -> URL {
        let trimmed = relativePath.hasPrefix("/") ? String(relativePath.dropFirst()) : relativePath
        return appendingPathComponent(trimmed)
    }
}
