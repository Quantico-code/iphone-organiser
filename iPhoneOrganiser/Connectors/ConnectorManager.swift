//
//  ConnectorManager.swift
//  iPhone Organiser
//
//  Owns the connectors, their connection state and the sync that fills the
//  Inbox. Views talk to this object, never to a connector directly.
//

import Foundation
import SwiftData
import UIKit

@MainActor
final class ConnectorManager: ObservableObject {

    // Connectors
    let microsoft = MicrosoftGraphConnector()
    let github = GitHubConnector()
    let eventKit = EventKitConnector()
    let notion = NotionConnector()
    let rss = RSSConnector()
    let school = SchoolFeedConnector()

    // State the UI watches
    @Published private(set) var busy: Set<ConnectorID> = []
    @Published private(set) var errors: [ConnectorID: String] = [:]
    @Published private(set) var agenda: [AgendaEvent] = []
    @Published private(set) var agendaIsSample = true
    @Published private(set) var lastSyncAt: Date?

    // GitHub device flow
    @Published var githubUserCode: String?
    @Published var githubVerificationURL: URL?

    private var context: ModelContext?

    init() {
        github.deviceCodeHandler = { [weak self] code, url in
            guard let self = self else { return }
            self.githubUserCode = code
            self.githubVerificationURL = url
        }
    }

    // MARK: - Setup

    func attach(_ context: ModelContext) {
        self.context = context
        SeedData.ensureConnectorAccounts(context: context)
    }

    func provider(for id: ConnectorID) -> ConnectorProviding {
        switch id {
        case .microsoft: return microsoft
        case .github: return github
        case .reminders: return eventKit
        case .notion: return notion
        case .rss: return rss
        case .schoolFeed: return school
        }
    }

    func error(for id: ConnectorID) -> String? {
        errors[id]
    }

    func isBusy(_ id: ConnectorID) -> Bool {
        busy.contains(id)
    }

    // MARK: - Accounts

    func account(for id: ConnectorID, in context: ModelContext) -> ConnectorAccount? {
        let all = (try? context.fetch(FetchDescriptor<ConnectorAccount>())) ?? []
        return all.first { $0.connectorID == id.rawValue }
    }

    func isConnected(_ id: ConnectorID, in context: ModelContext) -> Bool {
        account(for: id, in: context)?.isConnected ?? false
    }

    private func ensureAccount(for id: ConnectorID, in context: ModelContext) -> ConnectorAccount {
        if let existing = account(for: id, in: context) { return existing }
        let created = ConnectorAccount(connectorID: id.rawValue, isConnected: false, usesSampleData: true)
        context.insert(created)
        return created
    }

    // MARK: - Connect and disconnect

    func connect(_ id: ConnectorID, in context: ModelContext) async {
        guard !busy.contains(id) else { return }
        busy.insert(id)
        errors[id] = nil
        Haptics.play(.tap)

        do {
            let label = try await provider(for: id).connect()
            let account = ensureAccount(for: id, in: context)
            account.connect(label: label)
            try? context.save()

            // Real data replaces the sample rows for this source.
            removeSamples(for: id, in: context)
            await sync(id, in: context)
            githubUserCode = nil
            githubVerificationURL = nil
            Haptics.play(.success)
        } catch {
            errors[id] = error.localizedDescription
            Haptics.play(.warning)
        }

        busy.remove(id)
    }

    func disconnect(_ id: ConnectorID, in context: ModelContext) async {
        busy.insert(id)
        errors[id] = nil
        await provider(for: id).disconnect()

        if let account = account(for: id, in: context) {
            account.disconnect()
        }
        removeSamples(for: id, in: context)
        if id == .microsoft { agenda = [] }
        try? context.save()
        busy.remove(id)
        Haptics.play(.soft)
    }

    func updateInput(_ text: String, for id: ConnectorID) {
        switch id {
        case .notion:
            notion.inputToken = text
        case .rss:
            rss.inputFeeds = text
                .split(whereSeparator: { $0 == "\n" || $0 == "," })
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        case .schoolFeed:
            school.inputURL = text
        default:
            break
        }
    }

    // MARK: - Sync

    func sync(_ id: ConnectorID, in context: ModelContext) async {
        guard !busy.contains(id) else { return }
        let provider = self.provider(for: id)
        guard provider.isConfigured else { return }

        busy.insert(id)
        errors[id] = nil
        do {
            let payloads = try await provider.fetchItems()
            for payload in payloads {
                InboxService.addInboxItem(title: payload.title,
                                          summary: payload.summary,
                                          body: payload.body,
                                          source: payload.source,
                                          kind: payload.kind,
                                          receivedAt: payload.receivedAt,
                                          author: payload.author,
                                          linkURL: payload.linkURL,
                                          context: context)
            }
            if let account = account(for: id, in: context) {
                account.lastSyncAt = Date()
            }
            try? context.save()
            lastSyncAt = Date()
        } catch {
            errors[id] = error.localizedDescription
            Haptics.play(.warning)
        }
        busy.remove(id)
        await refreshAgenda()
    }

    func syncAll(in context: ModelContext) async {
        for id in ConnectorID.allCases where isConnected(id, in: context) {
            await sync(id, in: context)
        }
    }

    private func removeSamples(for id: ConnectorID, in context: ModelContext) {
        let sources = id.sources
        let all = (try? context.fetch(FetchDescriptor<InboxItem>())) ?? []
        for item in all where item.isSample && sources.contains(item.source) {
            context.delete(item)
        }
        try? context.save()
    }

    // MARK: - Agenda

    func refreshAgenda() async {
        let cal = DateText.calendar
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 2, to: start) ?? start

        var events: [AgendaEvent] = []
        events.append(contentsOf: eventKit.agenda(from: start, to: end))
        events.append(contentsOf: microsoft.cachedEvents)

        if events.isEmpty {
            agenda = SeedData.sampleEvents()
            agendaIsSample = true
        } else {
            agenda = events.sorted { $0.start < $1.start }
            agendaIsSample = false
        }
    }

    // MARK: - GitHub helpers

    func copyGitHubCode() {
        guard let code = githubUserCode else { return }
        UIPasteboard.general.string = code
        Haptics.play(.success)
    }
}

extension ConnectorID {
    /// Every inbox source this connector can produce.
    var sources: [InboxSource] {
        switch self {
        case .microsoft: return [.outlookMail, .teams, .calendar]
        case .github: return [.github]
        case .reminders: return [.reminders]
        case .notion: return [.notion]
        case .rss: return [.rss]
        case .schoolFeed: return [.schoolFeed]
        }
    }
}
