//
//  SeedData.swift
//  iPhone Organiser
//
//  First-run content so the app is fully usable before any connector is added.
//  Everything here is marked as sample data and is replaced when a real
//  connector syncs.
//

import Foundation
import SwiftData

enum SeedData {

    static func seedIfNeeded(context: ModelContext) {
        let alreadySeeded = UserDefaults.standard.bool(forKey: AppConfig.Storage.didSeedKey)
        let existingTasks = (try? context.fetchCount(FetchDescriptor<TaskItem>())) ?? 0
        let existingInbox = (try? context.fetchCount(FetchDescriptor<InboxItem>())) ?? 0
        guard !alreadySeeded || (existingTasks == 0 && existingInbox == 0) else {
            ensureConnectorAccounts(context: context)
            return
        }

        let now = Date()
        let projects = makeProjects(context: context)
        makeTasks(context: context, projects: projects, now: now)
        makeInbox(context: context, now: now)
        ensureConnectorAccounts(context: context)

        try? context.save()
        UserDefaults.standard.set(true, forKey: AppConfig.Storage.didSeedKey)
    }

    // MARK: - Connector rows

    static func ensureConnectorAccounts(context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<ConnectorAccount>())) ?? []
        for id in ConnectorID.allCases where !existing.contains(where: { $0.connectorID == id.rawValue }) {
            context.insert(ConnectorAccount(connectorID: id.rawValue,
                                            isConnected: false,
                                            usesSampleData: true,
                                            detail: nil))
        }
        try? context.save()
    }

    // MARK: - Projects

    @discardableResult
    static func makeProjects(context: ModelContext) -> [ProjectItem] {
        let definitions: [(String, String, String)] = [
            ("School", "D46A7E", "graduationcap.fill"),
            ("UCAS", "8B7BFF", "doc.text.fill"),
            ("Code", "2BC4A6", "chevron.left.forwardslash.chevron.right"),
            ("Personal", "F0A64B", "person.fill")
        ]
        var projects: [ProjectItem] = []
        for (index, definition) in definitions.enumerated() {
            let project = ProjectItem(name: definition.0,
                                      colourHex: definition.1,
                                      symbolName: definition.2,
                                      sortIndex: index)
            context.insert(project)
            projects.append(project)
        }
        return projects
    }

    // MARK: - Tasks

    static func makeTasks(context: ModelContext, projects: [ProjectItem], now: Date) {
        let cal = DateText.calendar
        func project(_ name: String) -> ProjectItem? {
            projects.first { $0.name == name }
        }
        func day(_ offset: Int, hour: Int = 17) -> Date? {
            guard let base = cal.date(byAdding: .day, value: offset, to: now) else { return nil }
            return cal.date(bySettingHour: hour, minute: 0, second: 0, of: base)
        }

        let tasks: [TaskItem] = [
            TaskItem(title: "Finish English coursework draft",
                     notes: "Add the comparison paragraph on chapter 12, then export as PDF.",
                     dueDate: day(-1),
                     priority: .high,
                     tags: ["english", "coursework"],
                     estimateMinutes: 90,
                     source: "manual",
                     project: project("School")),
            TaskItem(title: "Maths past paper 4",
                     notes: "Timed. Mark it straight after.",
                     dueDate: day(0, hour: 18),
                     priority: .medium,
                     tags: ["maths", "pastpaper"],
                     estimateMinutes: 45,
                     source: "manual",
                     project: project("School")),
            TaskItem(title: "UCAS personal statement — second draft",
                     notes: "Cut to 3,500 characters. Ask Mr Adey for a read.",
                     dueDate: day(2, hour: 21),
                     priority: .high,
                     tags: ["ucas", "writing"],
                     estimateMinutes: 120,
                     source: "manual",
                     project: project("UCAS")),
            TaskItem(title: "Reply to Dr Whitfield about the extension",
                     notes: "He moved the deadline to Friday. Send a short thank you.",
                     dueDate: day(0, hour: 20),
                     priority: .high,
                     tags: ["email"],
                     estimateMinutes: 10,
                     source: "freebuff",
                     project: project("School")),
            TaskItem(title: "Biology practical write-up",
                     notes: "Table of results, then the evaluation paragraph.",
                     dueDate: day(4),
                     priority: .medium,
                     tags: ["biology"],
                     estimateMinutes: 60,
                     source: "schoolFeed",
                     project: project("School")),
            TaskItem(title: "Return library book",
                     notes: "",
                     dueDate: day(0, hour: 16),
                     priority: .low,
                     tags: [],
                     estimateMinutes: 5,
                     source: "reminders",
                     project: project("Personal")),
            TaskItem(title: "Fix dark mode contrast on the settings screen",
                     notes: "Chips are too dim on black. Use the elevated surface colour.",
                     dueDate: nil,
                     priority: .low,
                     tags: ["bug", "ui"],
                     estimateMinutes: 40,
                     source: "github",
                     project: project("Code")),
            TaskItem(title: "Ship the portfolio site redesign",
                     notes: "Hero, case studies, then deploy.",
                     dueDate: day(6, hour: 22),
                     priority: .medium,
                     tags: ["web", "portfolio"],
                     estimateMinutes: 90,
                     source: "manual",
                     project: project("Code")),
            TaskItem(title: "Book dentist appointment",
                     notes: "",
                     dueDate: nil,
                     priority: .none,
                     tags: ["health"],
                     estimateMinutes: 10,
                     source: "manual",
                     project: project("Personal")),
            TaskItem(title: "Read the Notion UCAS checklist",
                     notes: "Check the reference step.",
                     dueDate: day(1, hour: 19),
                     priority: .medium,
                     tags: ["ucas"],
                     estimateMinutes: 15,
                     source: "notion",
                     project: project("UCAS"))
        ]

        for task in tasks {
            context.insert(task)
        }

        let done = TaskItem(title: "Physics flashcards — set 3",
                            notes: "",
                            dueDate: day(-1, hour: 21),
                            priority: .low,
                            tags: ["physics"],
                            estimateMinutes: 20,
                            source: "manual",
                            project: project("School"))
        done.markComplete(true)
        context.insert(done)
    }

    // MARK: - Inbox

    static func makeInbox(context: ModelContext, now: Date) {
        func ago(_ minutes: Int) -> Date {
            now.addingTimeInterval(-Double(minutes) * 60)
        }

        let items: [InboxItem] = [
            InboxItem(title: "Coursework deadline moved to Friday",
                      summary: "Dr Whitfield · English Literature",
                      body: "Hello all,\n\nAfter reviewing the mock timetable I have moved the coursework deadline to Friday 17:00. The same submission link applies.\n\nBest,\nDr Whitfield",
                      source: .outlookMail,
                      kind: .email,
                      receivedAt: ago(42),
                      isRead: false,
                      authorName: "Dr Whitfield",
                      linkURL: "https://outlook.office.com/mail/",
                      isSample: true),
            InboxItem(title: "Sam: are we still revising at 5?",
                      summary: "Year 13 Physics · Teams chat",
                      body: "I have the past paper printed. Library, back table?",
                      source: .teams,
                      kind: .chat,
                      receivedAt: ago(18),
                      isRead: false,
                      authorName: "Sam Okafor",
                      linkURL: "https://teams.microsoft.com/",
                      isSample: true),
            InboxItem(title: "Biology practical write-up is due Monday",
                      summary: "School feed · Year 13 Biology",
                      body: "Upload your write-up to the class folder before 09:00 Monday.",
                      source: .schoolFeed,
                      kind: .assignment,
                      receivedAt: ago(230),
                      isRead: false,
                      authorName: "Year 13 Biology",
                      linkURL: nil,
                      isSample: true),
            InboxItem(title: "Review requested: add retry to the sync queue",
                      summary: "github/portfolio-site · pull request #42",
                      body: "This retries failed syncs three times with a short backoff.",
                      source: .github,
                      kind: .pullRequest,
                      receivedAt: ago(96),
                      isRead: false,
                      authorName: "sam-o",
                      linkURL: "https://github.com",
                      isSample: true),
            InboxItem(title: "Issue assigned to you: settings screen contrast",
                      summary: "github/portfolio-site · #37 · accessibility",
                      body: "On the black background the chip labels are hard to read.",
                      source: .github,
                      kind: .issue,
                      receivedAt: ago(310),
                      isRead: false,
                      authorName: "github",
                      linkURL: "https://github.com",
                      isSample: true),
            InboxItem(title: "UCAS checklist updated",
                      summary: "Notion · Applications database",
                      body: "The reference step now needs your tutor's school email.",
                      source: .notion,
                      kind: .note,
                      receivedAt: ago(120),
                      isRead: false,
                      authorName: "Notion",
                      linkURL: "https://notion.so",
                      isSample: true),
            InboxItem(title: "Mock exam timetable is published",
                      summary: "Teams · Year 13 Computer Science",
                      body: "Paper 1 is Tuesday morning, paper 2 is Thursday afternoon.",
                      source: .teams,
                      kind: .chat,
                      receivedAt: ago(370),
                      isRead: false,
                      authorName: "Year 13 CS",
                      linkURL: "https://teams.microsoft.com/",
                      isSample: true),
            InboxItem(title: "New grading in SwiftUI: what changed",
                      summary: "Feed · Swift by Sundell",
                      body: "A short walk through the new gradient and shadow APIs.",
                      source: .rss,
                      kind: .article,
                      receivedAt: ago(500),
                      isRead: false,
                      authorName: "Swift by Sundell",
                      linkURL: nil,
                      isSample: true),
            InboxItem(title: "Two deadlines clash on Thursday",
                      summary: "Freebuff · attention signal",
                      body: "The biology write-up and the UCAS draft both land Thursday. Move one by a day.",
                      source: .freebuff,
                      kind: .signal,
                      receivedAt: ago(12),
                      isRead: false,
                      authorName: "Freebuff",
                      linkURL: nil,
                      isSample: true),
            InboxItem(title: "Return library book today",
                      summary: "Apple Reminders · Personal",
                      body: "The copy of Wide Sargasso Sea is due back today.",
                      source: .reminders,
                      kind: .reminder,
                      receivedAt: ago(600),
                      isRead: false,
                      authorName: "Reminders",
                      linkURL: nil,
                      isSample: true),
            InboxItem(title: "Freebuff: 6 unread emails, 2 need a reply",
                      summary: "Freebuff · sweep",
                      body: "Only the message from Dr Whitfield and the timetable notice need you.",
                      source: .freebuff,
                      kind: .signal,
                      receivedAt: ago(70),
                      isRead: false,
                      authorName: "Freebuff",
                      linkURL: nil,
                      isSample: true),
            InboxItem(title: "Library is open until 20:00 this week",
                      summary: "Outlook · School office",
                      body: "Extended hours during mock season.",
                      source: .outlookMail,
                      kind: .email,
                      receivedAt: ago(900),
                      isRead: true,
                      authorName: "School office",
                      linkURL: nil,
                      isSample: true),
            InboxItem(title: "Maths past paper 4 is due Thursday",
                      summary: "School feed · Year 13 Maths",
                      body: "Hand in your marked paper before the lesson.",
                      source: .schoolFeed,
                      kind: .assignment,
                      receivedAt: ago(1400),
                      isRead: true,
                      authorName: "Year 13 Maths",
                      linkURL: nil,
                      isSample: true),
            InboxItem(title: "Release v1.2 tagged",
                      summary: "github/portfolio-site",
                      body: "Your release was published.",
                      source: .github,
                      kind: .notification,
                      receivedAt: ago(1600),
                      isRead: true,
                      authorName: "github",
                      linkURL: "https://github.com",
                      isSample: true)
        ]

        for item in items {
            context.insert(item)
        }
    }

    // MARK: - Sample calendar

    static func sampleEvents(now: Date = Date()) -> [AgendaEvent] {
        let cal = DateText.calendar
        func at(_ hour: Int, _ minute: Int) -> Date {
            cal.date(bySettingHour: hour, minute: minute, second: 0, of: now) ?? now
        }
        return [
            AgendaEvent(id: UUID(),
                        title: "Physics lesson",
                        start: at(9, 0),
                        end: at(10, 10),
                        sourceLabel: "Timetable",
                        isAllDay: false,
                        location: "Lab 2"),
            AgendaEvent(id: UUID(),
                        title: "Maths lesson",
                        start: at(11, 10),
                        end: at(12, 20),
                        sourceLabel: "Timetable",
                        isAllDay: false,
                        location: "Room 14"),
            AgendaEvent(id: UUID(),
                        title: "CS coursework clinic",
                        start: at(14, 0),
                        end: at(15, 0),
                        sourceLabel: "Timetable",
                        isAllDay: false,
                        location: "IT3"),
            AgendaEvent(id: UUID(),
                        title: "Revision with Sam",
                        start: at(17, 0),
                        end: at(18, 0),
                        sourceLabel: "Calendar",
                        isAllDay: false,
                        location: "Library")
        ]
    }
}
