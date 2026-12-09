//
//  DataBriefing.swift
//  iPhone Organiser
//
//  A small, private summary of the user's own data. It is used to answer
//  questions in Ask and to give a model context. It never leaves the phone
//  unless a model host is configured, and then it only goes to that host.
//

import Foundation

struct Briefing {

    struct BriefTask: Equatable {
        let title: String
        let dueDate: Date?
        let dueLabel: String
        let priority: Priority
        let projectName: String?
        let isOverdue: Bool
    }

    struct BriefItem: Equatable {
        let title: String
        let source: String
        let kind: String
        let author: String
    }

    let now: Date
    let tasks: [BriefTask]
    let unread: [BriefItem]
    let events: [AgendaEvent]
    let inboxTotal: Int

    // MARK: - Building

    static func make(tasks: [TaskItem],
                     inbox: [InboxItem],
                     events: [AgendaEvent],
                     now: Date = Date()) -> Briefing {
        let openTasks = tasks
            .filter { !$0.isCompleted }
            .sorted { lhs, rhs in
                let left = lhs.dueDate ?? .distantFuture
                let right = rhs.dueDate ?? .distantFuture
                if left == right { return lhs.priority > rhs.priority }
                return left < right
            }
            .map { task in
                BriefTask(title: task.title,
                          dueDate: task.dueDate,
                          dueLabel: task.dueDate.map { DateText.dueLabel(for: $0, now: now) } ?? "no date",
                          priority: task.priority,
                          projectName: task.project?.name,
                          isOverdue: task.isOverdue(asOf: now))
            }

        let unreadItems = inbox
            .filter { $0.isVisibleInInbox && !$0.isRead }
            .sorted { $0.receivedAt > $1.receivedAt }
            .map { item in
                BriefItem(title: item.title,
                          source: item.source.title,
                          kind: item.kind.label,
                          author: item.authorName)
            }

        return Briefing(now: now,
                        tasks: openTasks,
                        unread: unreadItems,
                        events: FocusEngine.eventsToday(in: FocusContext(now: now, events: events)),
                        inboxTotal: inbox.filter { $0.isVisibleInInbox }.count)
    }

    // MARK: - Text for a model

    var promptText: String {
        var lines: [String] = []
        lines.append("Today is \(DateText.longDate(now)), \(DateText.timeString(now)).")
        lines.append("Open tasks (\(tasks.count)):")

        if tasks.isEmpty {
            lines.append("- none")
        } else {
            for task in tasks.prefix(20) {
                var line = "- \(task.title) — due \(task.dueLabel)"
                if task.priority != .none { line += ", \(task.priority.title.lowercased()) priority" }
                if let project = task.projectName { line += ", project \(project)" }
                lines.append(line)
            }
        }

        if !events.isEmpty {
            lines.append("Events today:")
            for event in events {
                lines.append("- \(event.title) \(DateText.timeString(event.start))–\(DateText.timeString(event.end))")
            }
        }

        lines.append("Unread items (\(unread.count)):")
        if unread.isEmpty {
            lines.append("- none")
        } else {
            for item in unread.prefix(15) {
                var line = "- \(item.title) (\(item.source) \(item.kind.lowercased())"
                if !item.author.isEmpty { line += ", from \(item.author)" }
                line += ")"
                lines.append(line)
            }
        }
        return lines.joined(separator: "\n")
    }

    var isEmpty: Bool {
        tasks.isEmpty && unread.isEmpty && events.isEmpty
    }
}
