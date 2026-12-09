//
//  InboxService.swift
//  iPhone Organiser
//
//  Everything that moves an item between the inbox and the task list.
//

import Foundation
import SwiftData

@MainActor
enum InboxService {

    // MARK: - Filing

    @discardableResult
    static func fileAsTask(_ item: InboxItem,
                           context: ModelContext,
                           dueDate: Date? = nil,
                           projects: [ProjectItem] = []) -> TaskItem {
        let task = TaskItem(title: item.title,
                            notes: item.body.isEmpty ? item.summary : item.body,
                            dueDate: dueDate,
                            priority: suggestedPriority(for: item),
                            tags: suggestedTags(for: item),
                            estimateMinutes: 30,
                            source: item.source.connector?.rawValue ?? item.source.rawValue,
                            project: suggestedProject(for: item, in: projects))
        context.insert(task)

        item.isRead = true
        item.filedTaskID = task.id
        item.archive()
        Haptics.play(.success)
        try? context.save()
        return task
    }

    static func snooze(_ item: InboxItem, until date: Date, context: ModelContext) {
        item.snooze(until: date)
        item.isRead = true
        try? context.save()
        Haptics.play(.soft)
    }

    static func archive(_ item: InboxItem, context: ModelContext) {
        item.archive()
        item.isRead = true
        try? context.save()
        Haptics.play(.soft)
    }

    static func markRead(_ item: InboxItem, context: ModelContext) {
        guard !item.isRead else { return }
        item.isRead = true
        try? context.save()
    }

    // MARK: - Intake

    /// Adds a task from any intake path: URL scheme, clipboard, bridge or the
    /// quick add sheet.
    @discardableResult
    static func addTask(from request: QuickAddRequest,
                        context: ModelContext,
                        projects: [ProjectItem] = []) -> TaskItem? {
        guard request.isValid else { return nil }
        let project = project(named: request.projectName, context: context, existing: projects)
        let task = TaskItem(title: request.title,
                            notes: request.notes,
                            dueDate: request.dueDate,
                            priority: request.priority,
                            tags: request.tags,
                            estimateMinutes: 30,
                            source: request.source,
                            project: project)
        context.insert(task)
        try? context.save()
        Haptics.play(.success)
        return task
    }

    /// Adds an inbox item, skipping a near-duplicate from the same source.
    @discardableResult
    static func addInboxItem(title: String,
                             summary: String,
                             body: String = "",
                             source: InboxSource,
                             kind: InboxKind,
                             receivedAt: Date = Date(),
                             author: String = "",
                             linkURL: String? = nil,
                             isSample: Bool = false,
                             context: ModelContext) -> InboxItem? {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return nil }
        if let duplicate = existingDuplicate(title: trimmedTitle, source: source, context: context) {
            return duplicate
        }
        let item = InboxItem(title: trimmedTitle,
                             summary: summary,
                             body: body,
                             source: source,
                             kind: kind,
                             receivedAt: receivedAt,
                             authorName: author,
                             linkURL: linkURL,
                             isSample: isSample)
        context.insert(item)
        try? context.save()
        return item
    }

    static func existingDuplicate(title: String, source: InboxSource, context: ModelContext) -> InboxItem? {
        let descriptor = FetchDescriptor<InboxItem>()
        let all = (try? context.fetch(descriptor)) ?? []
        return all.first {
            $0.sourceRaw == source.rawValue &&
            $0.title.compare(title, options: .caseInsensitive) == .orderedSame &&
            !$0.isArchived
        }
    }

    static func clearSamples(context: ModelContext) {
        let descriptor = FetchDescriptor<InboxItem>()
        let all = (try? context.fetch(descriptor)) ?? []
        for item in all where item.isSample {
            context.delete(item)
        }
        try? context.save()
    }

    // MARK: - Suggestions

    static func suggestedPriority(for item: InboxItem) -> Priority {
        let text = (item.title + " " + item.summary).lowercased()
        if text.contains("deadline") || text.contains("due") || text.contains("urgent") {
            return .high
        }
        switch item.kind {
        case .assignment, .issue, .pullRequest: return .medium
        default: return .none
        }
    }

    static func suggestedTags(for item: InboxItem) -> [String] {
        var tags: [String] = [item.source.title.lowercased()]
        let text = (item.title + " " + item.summary).lowercased()
        if text.contains("ucas") { tags.append("ucas") }
        if text.contains("coursework") { tags.append("coursework") }
        if text.contains("exam") { tags.append("exam") }
        return tags
    }

    static func suggestedProject(for item: InboxItem, in projects: [ProjectItem]) -> ProjectItem? {
        let text = (item.title + " " + item.summary).lowercased()
        if text.contains("ucas") { return projects.first { $0.name == "UCAS" } }
        if item.source == .github { return projects.first { $0.name == "Code" } }
        if item.source == .schoolFeed || item.source == .notion { return projects.first { $0.name == "School" } }
        if text.contains("coursework") || text.contains("exam") || text.contains("revision") {
            return projects.first { $0.name == "School" }
        }
        return nil
    }

    static func project(named name: String?,
                        context: ModelContext,
                        existing: [ProjectItem] = []) -> ProjectItem? {
        guard let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
            return nil
        }
        if let match = existing.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            return match
        }
        let all = (try? context.fetch(FetchDescriptor<ProjectItem>())) ?? []
        if let match = all.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            return match
        }
        let project = ProjectItem(name: name, sortIndex: all.count)
        context.insert(project)
        return project
    }

    // MARK: - Snooze presets

    static func snoozeOptions(now: Date = Date()) -> [(String, Date)] {
        let cal = DateText.calendar
        var options: [(String, Date)] = []
        if let later = cal.date(byAdding: .hour, value: 3, to: now) {
            options.append(("In 3 hours", later))
        }
        if let evening = cal.date(bySettingHour: 18, minute: 0, second: 0, of: now), evening > now {
            options.append(("This evening", evening))
        }
        if let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.date(bySettingHour: 8, minute: 0, second: 0, of: now) ?? now) {
            options.append(("Tomorrow morning", tomorrow))
        }
        if let weekend = cal.nextDate(after: now, matching: DateComponents(hour: 9, minute: 0, weekday: 7), matchingPolicy: .nextTime) {
            options.append(("This weekend", weekend))
        }
        if let week = cal.date(byAdding: .day, value: 7, to: now) {
            options.append(("Next week", week))
        }
        return options
    }
}
