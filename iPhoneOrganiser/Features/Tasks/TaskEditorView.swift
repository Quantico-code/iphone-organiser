//
//  TaskEditorView.swift
//  iPhone Organiser
//

import SwiftUI
import SwiftData

struct TaskEditorView: View {

    let task: TaskItem

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var router: AppRouter

    @Query(sort: \ProjectItem.sortIndex) private var projects: [ProjectItem]

    @State private var title: String
    @State private var notes: String
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var priority: Priority
    @State private var projectID: UUID?
    @State private var tagsText: String
    @State private var estimateMinutes: Int

    init(task: TaskItem) {
        self.task = task
        _title = State(initialValue: task.title)
        _notes = State(initialValue: task.notes)
        _hasDueDate = State(initialValue: task.dueDate != nil)
        _dueDate = State(initialValue: task.dueDate ?? TaskEditorView.defaultDueDate())
        _priority = State(initialValue: task.priority)
        _projectID = State(initialValue: task.project?.id)
        _tagsText = State(initialValue: task.tags.joined(separator: ", "))
        _estimateMinutes = State(initialValue: task.estimateMinutes)
    }

    static func defaultDueDate() -> Date {
        let cal = DateText.calendar
        let tomorrow = cal.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        return cal.date(bySettingHour: 17, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    titleCard
                    scheduleCard
                    detailsCard
                    dangerZone
                }
                .padding(Metrics.screenPadding)
                .padding(.bottom, 20)
            }
            .background(Palette.background)
            .navigationTitle("Edit task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Palette.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(Typeface.headline)
                        .foregroundStyle(isValid ? Palette.accent : Palette.textTertiary)
                        .disabled(!isValid)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Cards

    private var titleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Task title", text: $title, axis: .vertical)
                .font(Typeface.titleSmall)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityLabel("Task title")

            Divider().background(Palette.stroke)

            TextField("Notes", text: $notes, axis: .vertical)
                .font(Typeface.callout)
                .foregroundStyle(Palette.textSecondary)
                .lineLimit(2...6)
                .accessibilityLabel("Notes")
        }
        .cardStyle()
    }

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(isOn: $hasDueDate.animation(.spring(response: 0.28, dampingFraction: 0.85))) {
                Text("Due date")
                    .font(Typeface.bodyMedium)
                    .foregroundStyle(Palette.textPrimary)
            }
            .tint(Palette.accent)

            if hasDueDate {
                DatePicker("Due",
                           selection: $dueDate,
                           displayedComponents: [.date, .hourAndMinute])
                    .font(Typeface.callout)
                    .tint(Palette.accent)
                    .accessibilityLabel("Due date and time")

                HStack(spacing: 8) {
                    quickDueButton("Today", days: 0)
                    quickDueButton("Tomorrow", days: 1)
                    quickDueButton("In a week", days: 7)
                }
            }

            Divider().background(Palette.stroke)

            VStack(alignment: .leading, spacing: 8) {
                Text("Priority")
                    .font(Typeface.footnote)
                    .foregroundStyle(Palette.textSecondary)
                HStack(spacing: 8) {
                    ForEach(Priority.allCases) { value in
                        Button {
                            Haptics.play(.selection)
                            priority = value
                        } label: {
                            Text(value.shortTitle)
                                .font(Typeface.footnote)
                                .foregroundStyle(priority == value ? Palette.background : Palette.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(priority == value ? value.tint : Palette.surfaceSunken))
                                .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
                        }
                        .buttonStyle(PressableStyle(scale: 0.95))
                        .accessibilityAddTraits(priority == value ? [.isButton, .isSelected] : .isButton)
                        .accessibilityLabel("\(value.title) priority")
                    }
                }
            }
        }
        .cardStyle()
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Project")
                    .font(Typeface.footnote)
                    .foregroundStyle(Palette.textSecondary)
                Menu {
                    Button("No project") { projectID = nil }
                    ForEach(projects) { project in
                        Button(project.name) { projectID = project.id }
                    }
                } label: {
                    HStack {
                        Text(projects.first { $0.id == projectID }?.name ?? "No project")
                            .font(Typeface.bodyMedium)
                            .foregroundStyle(Palette.textPrimary)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Palette.textTertiary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous)
                            .fill(Palette.surfaceSunken)
                    )
                }
                .accessibilityLabel("Project, \(projects.first { $0.id == projectID }?.name ?? "none")")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Tags")
                    .font(Typeface.footnote)
                    .foregroundStyle(Palette.textSecondary)
                TextField("tags, separated by commas", text: $tagsText)
                    .font(Typeface.callout)
                    .foregroundStyle(Palette.textPrimary)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous)
                            .fill(Palette.surfaceSunken)
                    )
                    .accessibilityLabel("Tags")
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Estimated minutes")
                        .font(Typeface.footnote)
                        .foregroundStyle(Palette.textSecondary)
                    Spacer()
                    Text("\(estimateMinutes)")
                        .font(Typeface.footnote)
                        .foregroundStyle(Palette.textPrimary)
                        .monospacedDigit()
                }
                Stepper("Estimated minutes", value: $estimateMinutes, in: 5...480, step: 5)
                    .labelsHidden()
                    .tint(Palette.accent)
            }

            HStack(spacing: 6) {
                Chip(text: task.sourceLabel, symbolName: "arrow.down.left", tint: Palette.textSecondary)
                if task.isCompleted {
                    Chip(text: "Done", symbolName: "checkmark", tint: Palette.mint, filled: true)
                }
            }
        }
        .cardStyle()
    }

    private var dangerZone: some View {
        VStack(spacing: 10) {
            Button {
                withAnimation {
                    task.markComplete(!task.isCompleted)
                }
                try? context.save()
                Haptics.play(.soft)
                dismiss()
            } label: {
                Label(task.isCompleted ? "Mark as not done" : "Mark as done",
                      systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark.circle")
            }
            .buttonStyle(QuietButtonStyle())

            Button {
                context.delete(task)
                try? context.save()
                Haptics.play(.warning)
                router.showToast("Task deleted", symbolName: "trash")
                dismiss()
            } label: {
                Label("Delete task", systemImage: "trash")
                    .font(Typeface.subheadline)
                    .foregroundStyle(Palette.rose)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    // MARK: - Actions

    private func quickDueButton(_ label: String, days: Int) -> some View {
        Button {
            let cal = DateText.calendar
            let base = cal.date(byAdding: .day, value: days, to: Date()) ?? Date()
            dueDate = cal.date(bySettingHour: 17, minute: 0, second: 0, of: base) ?? base
            hasDueDate = true
            Haptics.play(.selection)
        } label: {
            Text(label)
                .font(Typeface.footnote)
                .foregroundStyle(Palette.textSecondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(Capsule().fill(Palette.surfaceSunken))
                .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
        }
        .buttonStyle(PressableStyle(scale: 0.95))
    }

    private func save() {
        guard isValid else { return }
        task.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        task.notes = notes
        task.dueDate = hasDueDate ? dueDate : nil
        task.priority = priority
        task.project = projects.first { $0.id == projectID }
        task.tags = tagsText
            .split(whereSeparator: { $0 == "," || $0 == " " })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        task.estimateMinutes = estimateMinutes
        try? context.save()
        Haptics.play(.success)
        dismiss()
    }
}
