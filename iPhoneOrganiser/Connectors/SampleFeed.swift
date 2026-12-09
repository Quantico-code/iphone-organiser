//
//  SampleFeed.swift
//  iPhone Organiser
//
//  Realistic stand-ins for each connector, so every screen works before
//  anything is connected. Rows are marked as sample data.
//

import Foundation

enum SampleFeed {

    static func items(for connector: ConnectorID, now: Date = Date()) -> [ConnectorPayload] {
        func ago(_ minutes: Int) -> Date {
            now.addingTimeInterval(-Double(minutes) * 60)
        }

        switch connector {
        case .microsoft:
            return [
                ConnectorPayload(title: "Coursework deadline moved to Friday",
                                 summary: "Dr Whitfield · English Literature",
                                 body: "I have moved the coursework deadline to Friday 17:00. The same submission link applies.",
                                 source: .outlookMail,
                                 kind: .email,
                                 receivedAt: ago(42),
                                 author: "Dr Whitfield",
                                 linkURL: "https://outlook.office.com/mail/"),
                ConnectorPayload(title: "Sam: are we still revising at 5?",
                                 summary: "Year 13 Physics · Teams chat",
                                 body: "I have the past paper printed. Library, back table?",
                                 source: .teams,
                                 kind: .chat,
                                 receivedAt: ago(18),
                                 author: "Sam Okafor",
                                 linkURL: "https://teams.microsoft.com/"),
                ConnectorPayload(title: "Mock exam timetable is published",
                                 summary: "Teams · Year 13 Computer Science",
                                 body: "Paper 1 Tuesday morning, paper 2 Thursday afternoon.",
                                 source: .teams,
                                 kind: .chat,
                                 receivedAt: ago(370),
                                 author: "Year 13 CS",
                                 linkURL: "https://teams.microsoft.com/"),
                ConnectorPayload(title: "Library is open until 20:00 this week",
                                 summary: "School office · Outlook",
                                 body: "Extended hours during mock season.",
                                 source: .outlookMail,
                                 kind: .email,
                                 receivedAt: ago(900),
                                 author: "School office")
            ]
        case .github:
            return [
                ConnectorPayload(title: "Review requested: add retry to the sync queue",
                                 summary: "github/portfolio-site · pull request #42",
                                 body: "Retries failed syncs three times with a short backoff.",
                                 source: .github,
                                 kind: .pullRequest,
                                 receivedAt: ago(96),
                                 author: "sam-o",
                                 linkURL: "https://github.com"),
                ConnectorPayload(title: "Issue assigned to you: settings screen contrast",
                                 summary: "github/portfolio-site · #37 · accessibility",
                                 body: "Chip labels are hard to read on the black background.",
                                 source: .github,
                                 kind: .issue,
                                 receivedAt: ago(310),
                                 author: "github",
                                 linkURL: "https://github.com"),
                ConnectorPayload(title: "Release v1.2 tagged",
                                 summary: "github/portfolio-site",
                                 body: "Your release was published.",
                                 source: .github,
                                 kind: .notification,
                                 receivedAt: ago(1600),
                                 author: "github",
                                 linkURL: "https://github.com")
            ]
        case .reminders:
            return [
                ConnectorPayload(title: "Return library book today",
                                 summary: "Apple Reminders · Personal",
                                 body: "The copy of Wide Sargasso Sea is due back today.",
                                 source: .reminders,
                                 kind: .reminder,
                                 receivedAt: ago(600),
                                 author: "Reminders")
            ]
        case .notion:
            return [
                ConnectorPayload(title: "UCAS checklist updated",
                                 summary: "Notion · Applications database",
                                 body: "The reference step now needs your tutor's school email.",
                                 source: .notion,
                                 kind: .note,
                                 receivedAt: ago(120),
                                 author: "Notion",
                                 linkURL: "https://notion.so")
            ]
        case .rss:
            return [
                ConnectorPayload(title: "What changed in SwiftUI this release",
                                 summary: "Swift by Sundell",
                                 body: "A short walk through the new gradient and shadow APIs.",
                                 source: .rss,
                                 kind: .article,
                                 receivedAt: ago(500),
                                 author: "Swift by Sundell"),
                ConnectorPayload(title: "How to revise with past papers",
                                 summary: "Study Skills feed",
                                 body: "Mark your own work straight after the paper.",
                                 source: .rss,
                                 kind: .article,
                                 receivedAt: ago(1800),
                                 author: "Study Skills")
            ]
        case .schoolFeed:
            return [
                ConnectorPayload(title: "Biology practical write-up is due Monday",
                                 summary: "Year 13 Biology",
                                 body: "Upload your write-up to the class folder before 09:00 Monday.",
                                 source: .schoolFeed,
                                 kind: .assignment,
                                 receivedAt: ago(230),
                                 author: "Year 13 Biology"),
                ConnectorPayload(title: "Maths past paper 4 is due Thursday",
                                 summary: "Year 13 Maths",
                                 body: "Hand in your marked paper before the lesson.",
                                 source: .schoolFeed,
                                 kind: .assignment,
                                 receivedAt: ago(1400),
                                 author: "Year 13 Maths")
            ]
        }
    }

    static func allItems(now: Date = Date()) -> [ConnectorPayload] {
        ConnectorID.allCases.flatMap { items(for: $0, now: now) }
    }
}
