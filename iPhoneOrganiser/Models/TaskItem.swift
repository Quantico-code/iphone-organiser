//
//  TaskItem.swift
//  iPhone Organiser
//

import Foundation
import SwiftUI
import SwiftData

@Model
final class TaskItem {

    @Attribute(.unique) var id: UUID
    var title: String
    var notes: String
    var createdAt: Date
    var dueDate: Date?
    var isCompleted: Bool
    var completedAt: Date?
    var priorityRaw: Int
    var tags: [String]
    var estimateMinutes: Int
    /// Where the task came from: "manual", a connector ID, or "freebuff".
    var sourceRaw: String

    var project: ProjectItem?

    init(title: String,
         notes: String = "",
         dueDate: Date? = nil,
         priority: Priority = .none,
         tags: [String] = [],
         estimateMinutes: Int = 30,
         source: String = "manual",
         project: ProjectItem? = nil) {
        self.id = UUID()
        self.title = title
        self.notes = notes
        self.createdAt = Date()
        self.dueDate = dueDate
        self.isCompleted = false
        self.completedAt = nil
        self.priorityRaw = priority.rawValue
        self.tags = tags
        self.estimateMinutes = estimateMinutes
        self.sourceRaw = source
        self.project = project
    }

    // MARK: - Derived values

    var priority: Priority {
        get { Priority(rawValue: priorityRaw) ?? .none }
        set { priorityRaw = newValue.rawValue }
    }

    var sourceLabel: String {
        switch sourceRaw {
        case "manual": return "Added by you"
        case "freebuff": return "Freebuff"
        default: return ConnectorID(rawValue: sourceRaw)?.shortTitle ?? sourceRaw.capitalisedFirst
        }
    }

    func isOverdue(asOf now: Date) -> Bool {
        guard !isCompleted, let dueDate = dueDate else { return false }
        return dueDate < Calendar.current.startOfDay(for: now)
    }

    func isDueToday(asOf now: Date) -> Bool {
        guard let dueDate = dueDate else { return false }
        return Calendar.current.isDate(dueDate, inSameDayAs: now)
    }

    func isDueThisWeek(asOf now: Date) -> Bool {
        guard let dueDate = dueDate else { return false }
        let cal = Calendar.current
        guard let week = cal.dateInterval(of: .weekOfYear, for: now) else { return false }
        return week.contains(dueDate)
    }

    var dueLabel: String? {
        guard let dueDate = dueDate else { return nil }
        return DateText.dueLabel(for: dueDate)
    }

    var dueTint: Color {
        guard !isCompleted else { return Palette.textTertiary }
        guard let dueDate = dueDate else { return Palette.textSecondary }
        let now = Date()
        if dueDate < Calendar.current.startOfDay(for: now) { return Palette.rose }
        if Calendar.current.isDateInToday(dueDate) { return Palette.amber }
        return Palette.textSecondary
    }

    func markComplete(_ complete: Bool) {
        isCompleted = complete
        completedAt = complete ? Date() : nil
    }

    /// Value snapshot used by the focus rules. Keeps the rules free of SwiftData.
    func focusCandidate(asOf now: Date) -> FocusCandidate {
        FocusCandidate(id: id,
                       title: title,
                       dueDate: dueDate,
                       priority: priority,
                       estimateMinutes: estimateMinutes,
                       projectName: project?.name,
                       isCompleted: isCompleted,
                       sourceLabel: sourceLabel,
                       tags: tags,
                       createdAt: createdAt)
    }
}

extension String {
    var capitalisedFirst: String {
        guard let first = first else { return self }
        return first.uppercased() + dropFirst()
    }
}
