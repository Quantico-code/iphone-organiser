//
//  TaskRows.swift
//  iPhone Organiser
//

import SwiftUI

// MARK: - Completion control

struct CompletionCircle: View {
    let isCompleted: Bool
    var tint: Color = Palette.accent
    var action: () -> Void

    var body: some View {
        Button(action: {
            Haptics.play(isCompleted ? .soft : .success)
            action()
        }) {
            ZStack {
                Circle()
                    .strokeBorder(isCompleted ? tint : Palette.strokeStrong, lineWidth: 1.8)
                    .frame(width: 24, height: 24)
                if isCompleted {
                    Circle()
                        .fill(tint)
                        .frame(width: 24, height: 24)
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.9))
        .accessibilityLabel(isCompleted ? "Mark as not done" : "Mark as done")
    }
}

// MARK: - Full row

struct TaskRow: View {
    let task: TaskItem
    var onToggle: () -> Void
    var onOpen: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            CompletionCircle(isCompleted: task.isCompleted, action: onToggle)

            VStack(alignment: .leading, spacing: 6) {
                Text(task.title)
                    .font(Typeface.bodyMedium)
                    .foregroundStyle(task.isCompleted ? Palette.textTertiary : Palette.textPrimary)
                    .strikethrough(task.isCompleted, color: Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 6) {
                    if let due = task.dueLabel {
                        Chip(text: due,
                             symbolName: "clock",
                             tint: task.dueTint,
                             filled: task.isOverdue(asOf: Date()) || task.isDueToday(asOf: Date()))
                    }
                    if task.priority == .high || task.priority == .medium {
                        Chip(text: task.priority.shortTitle,
                             symbolName: task.priority.symbolName,
                             tint: task.priority.tint,
                             filled: task.priority == .high)
                    }
                    if let project = task.project {
                        Chip(text: project.name,
                             symbolName: project.symbolName,
                             tint: project.colour)
                    }
                }
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 10)
        .padding(.trailing, 6)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Opens the task")
        .accessibilityAction(named: task.isCompleted ? "Mark as not done" : "Mark as done") {
            onToggle()
        }
    }

    private var accessibilityText: String {
        var parts: [String] = [task.title]
        if let due = task.dueLabel { parts.append(due) }
        if task.priority != .none { parts.append("\(task.priority.title) priority") }
        if let project = task.project { parts.append("Project \(project.name)") }
        if task.isCompleted { parts.append("Done") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Compact row

struct TaskMiniRow: View {
    let task: TaskItem
    var onToggle: () -> Void
    var onOpen: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            CompletionCircle(isCompleted: task.isCompleted, action: onToggle)

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .font(Typeface.bodyMedium)
                    .foregroundStyle(task.isCompleted ? Palette.textTertiary : Palette.textPrimary)
                    .strikethrough(task.isCompleted, color: Palette.textTertiary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if let due = task.dueLabel {
                    Text(due)
                        .font(Typeface.caption)
                        .foregroundStyle(task.dueTint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if task.priority == .high {
                Circle()
                    .fill(Palette.rose)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(task.title + (task.dueLabel.map { ", \($0)" } ?? ""))
        .accessibilityHint("Opens the task")
    }
}

// MARK: - Event row

struct EventRow: View {
    let event: AgendaEvent
    var isPast: Bool = false

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 2) {
                Text(DateText.timeString(event.start))
                    .font(Typeface.subheadline)
                    .foregroundStyle(isPast ? Palette.textTertiary : Palette.textPrimary)
                Rectangle()
                    .fill(isPast ? Palette.stroke : Palette.calendarTint)
                    .frame(width: 2, height: 16)
                    .clipShape(Capsule())
            }
            .frame(width: 46)

            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(Typeface.bodyMedium)
                    .foregroundStyle(isPast ? Palette.textTertiary : Palette.textPrimary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text("\(DateText.timeString(event.start))–\(DateText.timeString(event.end))")
                    if let place = event.location, !place.isEmpty {
                        Text("· \(place)")
                    }
                }
                .font(Typeface.caption)
                .foregroundStyle(Palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(event.title), \(DateText.timeString(event.start)) to \(DateText.timeString(event.end))" + (event.location.map { ", \($0)" } ?? ""))
    }
}

extension Palette {
    static var calendarTint: Color {
        Color(hex: 0xFF8A65)
    }
}
