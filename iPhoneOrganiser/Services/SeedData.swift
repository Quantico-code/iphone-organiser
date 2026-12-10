//
//  SeedData.swift
//  iPhone Organiser
//
//  The app ships empty. The only rows created here are the connector
//  accounts, so Settings can show each service before anything is connected.
//  Everything else in the app comes from your own connectors.
//

import Foundation
import SwiftData

enum SeedData {

    /// Set once the old demo content has been removed.
    private static let purgeKey = "data.purged.demo.v2"

    static func seedIfNeeded(context: ModelContext) {
        ensureConnectorAccounts(context: context)
        removeDemoContent(context: context)
    }

    // MARK: - Connector rows

    static func ensureConnectorAccounts(context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<ConnectorAccount>())) ?? []
        for id in ConnectorID.allCases where !existing.contains(where: { $0.connectorID == id.rawValue }) {
            context.insert(ConnectorAccount(connectorID: id.rawValue,
                                            isConnected: false,
                                            usesSampleData: false,
                                            detail: nil))
        }
        try? context.save()
    }

    // MARK: - Remove the old demo content

    /// Older builds seeded a demo inbox and demo tasks. Remove them once, so
    /// the app starts clean on an iPhone that already has the old data.
    static func removeDemoContent(context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: purgeKey) else { return }

        let items = (try? context.fetch(FetchDescriptor<InboxItem>())) ?? []
        for item in items where item.isSample {
            context.delete(item)
        }

        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        for task in tasks where legacyTaskTitles.contains(task.title) {
            context.delete(task)
        }
        try? context.save()

        let projects = (try? context.fetch(FetchDescriptor<ProjectItem>())) ?? []
        let remaining = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        for project in projects where legacyProjectNames.contains(project.name) {
            let isUsed = remaining.contains { $0.project?.id == project.id }
            if !isUsed { context.delete(project) }
        }
        try? context.save()

        UserDefaults.standard.set(true, forKey: purgeKey)
    }

    /// Titles of the demo tasks the first build created.
    private static let legacyTaskTitles: Set<String> = [
        "Finish English coursework draft",
        "Maths past paper 4",
        "UCAS personal statement — second draft",
        "Reply to Dr Whitfield about the extension",
        "Biology practical write-up",
        "Return library book",
        "Fix dark mode contrast on the settings screen",
        "Ship the portfolio site redesign",
        "Book dentist appointment",
        "Read the Notion UCAS checklist",
        "Physics flashcards — set 3"
    ]

    private static let legacyProjectNames: Set<String> = [
        "School",
        "UCAS",
        "Code",
        "Personal"
    ]
}
