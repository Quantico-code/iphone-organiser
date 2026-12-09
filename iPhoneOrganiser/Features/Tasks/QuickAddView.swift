//
//  QuickAddView.swift
//  iPhone Organiser
//
//  The one-tap path to a new task. Also used by the URL scheme and the
//  clipboard, which prefill the fields.
//

import SwiftUI
import SwiftData

struct QuickAddView: View {

    var prefill: QuickAddRequest?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var router: AppRouter

    @Query(sort: \ProjectItem.sortIndex) private var projects: [ProjectItem]

    @State private var title: String
    @State private var notes: String
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var priority: Priority
    @State private var projectName: String?
    @State private var tags: [String]
    @FocusState private var titleFocused: Bool

    init(prefill: QuickAddRequest? = nil) {
        self.prefill = prefill
        let calendar = DateText.calendar
        let defaultDue = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
        _title = State(initialValue: prefill?.title ?? "")
        _notes = State(initialValue: prefill?.notes ?? "")
        _hasDueDate = State(initialValue: prefill?.dueDate != nil)
        _dueDate = State(initialValue: prefill?.dueDate ?? defaultDue)
        _priority = State(initialValue: prefill?.priority ?? .none)
        _projectName = State(initialValue: prefill?.projectName)
        _tags = State(initialValue: prefill?.tags ?? [])
    }

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("What needs doing?", text: $title, axis: .vertical)
                        .font(Typeface.title)
                        .foregroundStyle(Palette.textPrimary)
                        .focused($titleFocused)
                        .submitLabel(.done)
                        .padding(.vertical, 6)
                        .accessibilityLabel("Task title")

                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .font(Typeface.callout)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1...4)
                        .padding(.bottom, 4)
                        .accessibilityLabel("Notes")

                    Divider().background(Palette.stroke)

                    dateRow
                    Divider().background(Palette.stroke)
                    priorityRow
                    Divider().background(Palette.stroke)
                    projectRow

                    if !tags.isEmpty {
                        TagFlow(spacing: 6, rowSpacing: 6) {
                            ForEach(tags, id: \.self) { tag in
                                Chip(text: "#\(tag)", tint: Palette.textSecondary)
                            }
                        }
                    }

                    Button {
                        save()
                    } label: {
                        Text("Add task")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!isValid)
                    .opacity(isValid ? 1 : 0.5)
                    .padding(.top, 6)
                }
                .padding(Metrics.screenPadding)
            }
            .background(Palette.background)
            .navigationTitle("Quick add")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear {
            if title.isEmpty { titleFocused = true }
        }
    }

    // MARK: - Rows

    private var dateRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Due", systemImage: "calendar")
                    .font(Typeface.bodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                Spacer()
                Toggle("", isOn: $hasDueDate.animation(.spring(response: 0.28, dampingFraction: 0.85)))
                    .labelsHidden()
                    .tint(Palette.accent)
                    .accessibilityLabel("Has a due date")
            }

            if hasDueDate {
                DatePicker("Due date",
                           selection: $dueDate,
                           displayedComponents: [.date, .hourAndMinute])
                    .font(Typeface.callout)
                    .tint(Palette.accent)
                    .accessibilityLabel("Due date and time")

                HStack(spacing: 8) {
                    dateChip("Today", days: 0)
                    dateChip("Tomorrow", days: 1)
                    dateChip("Next week", days: 7)
                }
            }
        }
    }

    private var priorityRow: some View {
        HStack {
            Label("Priority", systemImage: "flag")
                .font(Typeface.bodyMedium)
                .foregroundStyle(Palette.textPrimary)

            Spacer(minLength: 8)

            Menu {
                ForEach(Priority.allCases) { value in
                    Button(value.title) { priority = value }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(priority.title)
                        .font(Typeface.subheadline)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(priority == .none ? Palette.textSecondary : priority.tint)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Capsule().fill(Palette.surfaceSunken))
            }
            .accessibilityLabel("Priority, \(priority.title)")
        }
    }

    private var projectRow: some View {
        HStack {
            Label("Project", systemImage: "folder")
                .font(Typeface.bodyMedium)
                .foregroundStyle(Palette.textPrimary)

            Spacer(minLength: 8)

            Menu {
                Button("No project") { projectName = nil }
                ForEach(projects) { project in
                    Button(project.name) { projectName = project.name }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(projectName ?? "None")
                        .font(Typeface.subheadline)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(projectName == nil ? Palette.textSecondary : Palette.accent)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Capsule().fill(Palette.surfaceSunken))
            }
            .accessibilityLabel("Project, \(projectName ?? "none")")
        }
    }

    private func dateChip(_ label: String, days: Int) -> some View {
        Button {
            let calendar = DateText.calendar
            let base = calendar.date(byAdding: .day, value: days, to: Date()) ?? Date()
            dueDate = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: base) ?? base
            hasDueDate = true
            Haptics.play(.selection)
        } label: {
            Text(label)
                .font(Typeface.footnote)
                .foregroundStyle(Palette.textSecondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(Capsule().fill(Palette.surfaceSunken))
                .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
        }
        .buttonStyle(PressableStyle(scale: 0.95))
    }

    // MARK: - Save

    private func save() {
        guard isValid else { return }
        var request = prefill ?? QuickAddRequest(title: title)
        request.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        request.notes = notes
        request.dueDate = hasDueDate ? dueDate : nil
        request.priority = priority
        request.projectName = projectName
        request.tags = tags
        request.source = prefill?.source ?? "manual"

        if let task = InboxService.addTask(from: request, context: context, projects: projects) {
            router.showToast("Added “\(task.title)”", symbolName: "plus.circle.fill")
        }
        dismiss()
    }
}
