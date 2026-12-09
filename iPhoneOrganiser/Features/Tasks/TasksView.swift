//
//  TasksView.swift
//  iPhone Organiser
//

import SwiftUI
import SwiftData

struct TasksView: View {

    let tasks: [TaskItem]
    let projects: [ProjectItem]

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @EnvironmentObject private var router: AppRouter

    @State private var draftTitle = ""
    @State private var showCompleted = false
    @State private var projectFilter: UUID?
    @FocusState private var isQuickFieldFocused: Bool

    private var now: Date { Date() }

    private var filtered: [TaskItem] {
        tasks.filter { task in
            if !showCompleted && task.isCompleted { return false }
            if let projectFilter = projectFilter, task.project?.id != projectFilter { return false }
            return true
        }
    }

    private var sections: [TaskSection] {
        let open = filtered.filter { !$0.isCompleted }
        let overdue = open
            .filter { $0.isOverdue(asOf: now) }
            .sorted { ($0.dueDate ?? now) < ($1.dueDate ?? now) }
        let today = open
            .filter { $0.isDueToday(asOf: now) && !$0.isOverdue(asOf: now) }
            .sorted { ($0.dueDate ?? now) < ($1.dueDate ?? now) }
        let week = open
            .filter { task in
                guard let due = task.dueDate else { return false }
                return due > now && !task.isDueToday(asOf: now) && task.isDueThisWeek(asOf: now)
            }
            .sorted { ($0.dueDate ?? now) < ($1.dueDate ?? now) }
        let later = open
            .filter { task in
                guard let due = task.dueDate else { return false }
                return due > now && !task.isDueThisWeek(asOf: now)
            }
            .sorted { ($0.dueDate ?? now) < ($1.dueDate ?? now) }
        let undated = open
            .filter { $0.dueDate == nil }
            .sorted { lhs, rhs in
                if lhs.priority != rhs.priority { return lhs.priority > rhs.priority }
                return lhs.createdAt > rhs.createdAt
            }
        let done = filtered
            .filter { $0.isCompleted }
            .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }

        var result: [TaskSection] = []
        if !overdue.isEmpty { result.append(TaskSection(title: "Overdue", tint: Palette.rose, tasks: overdue)) }
        if !today.isEmpty { result.append(TaskSection(title: "Today", tint: Palette.amber, tasks: today)) }
        if !week.isEmpty { result.append(TaskSection(title: "This week", tint: Palette.accent, tasks: week)) }
        if !later.isEmpty { result.append(TaskSection(title: "Later", tint: Palette.textSecondary, tasks: later)) }
        if !undated.isEmpty { result.append(TaskSection(title: "No date", tint: Palette.textSecondary, tasks: undated)) }
        if showCompleted && !done.isEmpty { result.append(TaskSection(title: "Done", tint: Palette.mint, tasks: done)) }
        return result
    }

    private var openCount: Int {
        tasks.filter { !$0.isCompleted }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                quickAddField
                projectFilterBar

                if sections.isEmpty {
                    EmptyStateView(symbolName: "checkmark.circle",
                                   title: "No tasks here",
                                   message: "Use the field above, or the + button, to add your first task.",
                                   actionTitle: nil,
                                   action: nil)
                        .cardStyle()
                } else {
                    ForEach(sections) { section in
                        sectionView(section)
                    }
                }

                Toggle(isOn: $showCompleted.animation(.spring(response: 0.3, dampingFraction: 0.85))) {
                    Text("Show completed")
                        .font(Typeface.footnote)
                        .foregroundStyle(Palette.textSecondary)
                }
                .tint(Palette.accent)
                .padding(.horizontal, 4)
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(Palette.background)
    }

    // MARK: - Header

    private var header: some View {
        ScreenHeader(eyebrow: "Tasks",
                     title: openCount == 1 ? "1 open task" : "\(openCount) open tasks",
                     subtitle: "\(projects.count) projects · stored on this iPhone") {
            Button {
                Haptics.play(.tap)
                router.openQuickAdd()
            } label: {
                Image(systemName: "text.badge.plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Palette.accent.opacity(0.14)))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Open the full quick add sheet")
        }
    }

    // MARK: - Quick add

    private var quickAddField: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Palette.textTertiary)
                .accessibilityHidden(true)

            TextField("Add a task", text: $draftTitle)
                .font(Typeface.bodyMedium)
                .foregroundStyle(Palette.textPrimary)
                .focused($isQuickFieldFocused)
                .submitLabel(.done)
                .onSubmit(addDraft)
                .accessibilityLabel("New task title")

            if !draftTitle.isEmpty {
                Button(action: addDraft) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Palette.accent)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Add task")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(
            RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous)
                .fill(Palette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous)
                .strokeBorder(isQuickFieldFocused ? Palette.accent.opacity(0.6) : Palette.stroke, lineWidth: 1)
        )
    }

    private var projectFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                projectChip(nil, label: "All projects")
                ForEach(projects) { project in
                    projectChip(project.id, label: project.name)
                }
            }
        }
        .scrollClipDisabled()
    }

    private func projectChip(_ id: UUID?, label: String) -> some View {
        let isSelected = projectFilter == id
        return Button {
            Haptics.play(.selection)
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                projectFilter = id
            }
        } label: {
            Text(label)
                .font(Typeface.footnote)
                .foregroundStyle(isSelected ? Palette.background : Palette.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(isSelected ? Palette.textPrimary : Palette.surface))
                .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Palette.stroke, lineWidth: 1))
        }
        .buttonStyle(PressableStyle(scale: 0.95))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Sections

    private func sectionView(_ section: TaskSection) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Circle()
                    .fill(section.tint)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                Text(section.title)
                    .font(Typeface.headline)
                    .foregroundStyle(Palette.textPrimary)
                Text("\(section.tasks.count)")
                    .font(Typeface.caption)
                    .foregroundStyle(Palette.textTertiary)
                Spacer()
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(Array(section.tasks.enumerated()), id: \.element.id) { index, task in
                    TaskRow(task: task,
                            onToggle: { toggle(task) },
                            onOpen: { router.editingTask = task })
                        .contextMenu {
                            Button {
                                router.editingTask = task
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            Button {
                                toggle(task)
                            } label: {
                                Label(task.isCompleted ? "Mark as not done" : "Mark as done",
                                      systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark")
                            }
                            Menu("Priority") {
                                ForEach(Priority.allCases) { priority in
                                    Button(priority.title) {
                                        task.priority = priority
                                        try? context.save()
                                    }
                                }
                            }
                            Divider()
                            Button(role: .destructive) {
                                delete(task)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }

                    if index < section.tasks.count - 1 {
                        Divider().background(Palette.stroke)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .fill(Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .strokeBorder(Palette.stroke, lineWidth: 1)
            )
        }
    }

    // MARK: - Actions

    private func addDraft() {
        let title = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        var request = QuickAddRequest(title: title)
        request.projectName = projects.first { $0.id == projectFilter }?.name
        InboxService.addTask(from: request, context: context, projects: projects)
        draftTitle = ""
        Haptics.play(.success)
        router.showToast("Added “\(title)”", symbolName: "plus.circle.fill")
    }

    private func toggle(_ task: TaskItem) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            task.markComplete(!task.isCompleted)
        }
        try? context.save()
    }

    private func delete(_ task: TaskItem) {
        withAnimation {
            context.delete(task)
        }
        try? context.save()
        Haptics.play(.warning)
    }
}

struct TaskSection: Identifiable {
    var id: String { title }
    let title: String
    let tint: Color
    let tasks: [TaskItem]
}
