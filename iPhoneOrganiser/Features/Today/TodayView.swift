//
//  TodayView.swift
//  iPhone Organiser
//
//  One screen that answers "what needs me now".
//

import SwiftUI
import SwiftData

struct TodayView: View {

    let tasks: [TaskItem]
    let inbox: [InboxItem]
    let projects: [ProjectItem]

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass

    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var connectors: ConnectorManager
    @EnvironmentObject private var bridge: FreebuffBridge
    @EnvironmentObject private var assistant: AssistantService

    @State private var refinedPlan: FocusPlan?
    @State private var isRefining = false
    @State private var selectedItem: InboxItem?

    private var now: Date { Date() }
    private var isWide: Bool { sizeClass == .regular }

    // MARK: - Derived data

    private var openTasks: [TaskItem] {
        tasks.filter { !$0.isCompleted }
    }

    private var overdueTasks: [TaskItem] {
        openTasks
            .filter { $0.isOverdue(asOf: now) }
            .sorted { ($0.dueDate ?? now) < ($1.dueDate ?? now) }
    }

    private var upcomingTasks: [TaskItem] {
        openTasks
            .filter { task in
                guard let due = task.dueDate else { return false }
                return !task.isOverdue(asOf: now) && due < (Calendar.current.date(byAdding: .day, value: 14, to: now) ?? now)
            }
            .sorted { ($0.dueDate ?? now) < ($1.dueDate ?? now) }
    }

    private var events: [AgendaEvent] {
        FocusEngine.eventsToday(in: FocusContext(now: now, events: connectors.agenda))
            .filter { !$0.isAllDay }
    }

    private var worthReading: [InboxItem] {
        Array(inbox.worthReading.prefix(3))
    }

    private var basePlan: FocusPlan {
        FocusEngine.makePlan(tasks: tasks, inbox: inbox, events: connectors.agenda, now: now)
    }

    private var plan: FocusPlan {
        refinedPlan ?? basePlan
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionGap) {
                header

                FocusCard(plan: plan,
                          isRefining: isRefining,
                          onStart: startPrimary)
                    .task(id: basePlan.primary.headline) {
                        await refineIfPossible()
                    }

                if isWide {
                    HStack(alignment: .top, spacing: 22) {
                        VStack(alignment: .leading, spacing: Metrics.sectionGap) {
                            deadlinesSection
                            eventsSection
                        }
                        VStack(alignment: .leading, spacing: Metrics.sectionGap) {
                            if !overdueTasks.isEmpty { overdueSection }
                            readingSection
                            freebuffFooter
                        }
                    }
                } else {
                    deadlinesSection
                    if !overdueTasks.isEmpty { overdueSection }
                    eventsSection
                    readingSection
                    freebuffFooter
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(Palette.background)
        .sheet(item: $selectedItem) { item in
            InboxDetailView(item: item)
        }
    }

    // MARK: - Header

    private var header: some View {
        ScreenHeader(eyebrow: DateText.greeting(),
                     title: DateText.longDate(now),
                     subtitle: subtitleLine) {
            HStack(spacing: 8) {
                Button {
                    Haptics.play(.tap)
                    router.showingAsk = true
                } label: {
                    Image(systemName: "sparkles")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Palette.accent.opacity(0.14)))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Ask about your data")

                Button {
                    Haptics.play(.tap)
                    router.select(.settings)
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Palette.surfaceSunken))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Settings")
            }
        }
    }

    private var subtitleLine: String {
        let due = overdueTasks.count + openTasks.filter { $0.isDueToday(asOf: now) }.count
        let parts = [
            due == 0 ? "Nothing due today" : (due == 1 ? "1 due today" : "\(due) due today"),
            events.isEmpty ? "no events" : (events.count == 1 ? "1 event" : "\(events.count) events")
        ]
        return parts.joined(separator: " · ")
    }

    // MARK: - Sections

    private var deadlinesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("Next deadlines",
                          subtitle: upcomingTasks.isEmpty ? "Nothing dated in the next two weeks" : "In date order") {
                if !upcomingTasks.isEmpty {
                    Button("All tasks") {
                        router.select(.tasks)
                    }
                    .font(Typeface.footnote)
                    .foregroundStyle(Palette.accent)
                }
            }

            if upcomingTasks.isEmpty {
                emptyCard(symbol: "calendar.badge.checkmark",
                          title: "No dated work",
                          message: "Add a task with a due date and it will appear here.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(upcomingTasks.prefix(4).enumerated()), id: \.element.id) { index, task in
                        TaskMiniRow(task: task,
                                    onToggle: { toggle(task) },
                                    onOpen: { router.editingTask = task })
                        if index < min(4, upcomingTasks.count) - 1 {
                            Divider().background(Palette.stroke)
                        }
                    }
                }
                .cardStyle()
            }
        }
    }

    private var overdueSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("Overdue",
                          subtitle: overdueTasks.count == 1 ? "1 task is late" : "\(overdueTasks.count) tasks are late")

            VStack(spacing: 0) {
                ForEach(Array(overdueTasks.prefix(4).enumerated()), id: \.element.id) { index, task in
                    TaskMiniRow(task: task,
                                onToggle: { toggle(task) },
                                onOpen: { router.editingTask = task })
                    if index < min(4, overdueTasks.count) - 1 {
                        Divider().background(Palette.stroke)
                    }
                }
            }
            .cardStyle()
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                    .strokeBorder(Palette.rose.opacity(0.28), lineWidth: 1)
            )
        }
    }

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("Today",
                          subtitle: events.isEmpty ? "No calendar connected" : "From your calendar")

            if events.isEmpty {
                Button {
                    Haptics.play(.soft)
                    router.select(.settings)
                } label: {
                    emptyCard(symbol: "calendar.badge.plus",
                              title: "No events today",
                              message: "Allow Calendar in Settings → Connections to see your day here.")
                }
                .buttonStyle(PressableStyle(scale: 0.99))
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(events) { event in
                        EventRow(event: event, isPast: event.end < now)
                    }
                }
                .cardStyle()
            }
        }
    }

    private var readingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("Worth reading",
                          subtitle: "Unread, highest value first") {
                if !worthReading.isEmpty {
                    Button("Inbox") {
                        router.select(.inbox)
                    }
                    .font(Typeface.footnote)
                    .foregroundStyle(Palette.accent)
                }
            }

            if worthReading.isEmpty {
                emptyCard(symbol: "checkmark.circle",
                          title: "Inbox is clear",
                          message: "Nothing unread. Enjoy it.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(worthReading.enumerated()), id: \.element.id) { index, item in
                        Button {
                            Haptics.play(.soft)
                            selectedItem = item
                        } label: {
                            HStack(alignment: .top, spacing: 11) {
                                SourceBadge(source: item.source, size: 34)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(Typeface.subheadline)
                                        .foregroundStyle(Palette.textPrimary)
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(2)
                                    Text("\(item.source.title) · \(item.timeLabel)")
                                        .font(Typeface.caption)
                                        .foregroundStyle(Palette.textSecondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 9)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle(scale: 0.99))
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(item.title), from \(item.source.title), \(item.timeLabel)")

                        if index < worthReading.count - 1 {
                            Divider().background(Palette.stroke)
                        }
                    }
                }
                .cardStyle()
            }
        }
    }

    private var freebuffFooter: some View {
        Button {
            Haptics.play(.soft)
            router.select(.settings)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "bolt.horizontal.circle.fill")
                    .foregroundStyle(Palette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Freebuff bridge")
                        .font(Typeface.footnote)
                        .foregroundStyle(Palette.textPrimary)
                    Text(bridge.status.label)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
                Spacer(minLength: 0)
                StatusDot(isOn: bridge.status.isReachable)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(
                RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous)
                    .fill(Palette.surfaceSunken)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.99))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Freebuff bridge, \(bridge.status.label). Opens settings.")
    }

    // MARK: - Small pieces

    private func emptyCard(symbol: String, title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Typeface.subheadline)
                    .foregroundStyle(Palette.textPrimary)
                Text(message)
                    .font(Typeface.caption)
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .cardStyle(padding: 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Actions

    private func startPrimary() {
        guard let id = plan.primary.taskID,
              let task = tasks.first(where: { $0.id == id }) else { return }
        router.editingTask = task
    }

    private func toggle(_ task: TaskItem) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            task.markComplete(!task.isCompleted)
        }
        try? context.save()
        if task.isCompleted {
            router.showToast("Done: \(task.title)", symbolName: "checkmark.circle.fill")
        }
    }

    private func refineIfPossible() async {
        guard !assistant.connection.isReady else {
            await runRefine()
            return
        }
        await assistant.checkConnection()
        if assistant.connection.isReady {
            await runRefine()
        }
    }

    @MainActor
    private func runRefine() async {
        isRefining = true
        let briefing = Briefing.make(tasks: tasks, inbox: inbox, events: connectors.agenda)
        let refined = await assistant.refineFocus(basePlan, briefing: briefing)
        withAnimation(.easeInOut(duration: 0.25)) {
            refinedPlan = refined
        }
        isRefining = false
    }
}

// MARK: - Previews

struct TodayView_Previews: PreviewProvider {
    static var previews: some View {
        FocusCardPreviewHost()
            .previewDisplayName("Focus card · dark")

        FocusCardPreviewHost()
            .preferredColorScheme(.light)
            .previewDisplayName("Focus card · light")
    }
}

/// A small stand-in so the focus card can be looked at without a data store.
private struct FocusCardPreviewHost: View {
    private var plan: FocusPlan {
        let primary = FocusRecommendation(
            kind: .task,
            headline: "Finish English coursework draft",
            reason: "Overdue by a day · high priority · School · 45 min free before Revision with Sam",
            detailLines: ["Free from 16:10 to 17:00", "About 90 min", "School"],
            score: 122,
            estimatedMinutes: 90)
        let next = [
            FocusRecommendation(kind: .task,
                                headline: "Maths past paper 4",
                                reason: "Due today · 18:00",
                                score: 88),
            FocusRecommendation(kind: .task,
                                headline: "Reply to Dr Whitfield",
                                reason: "Due today · high priority · 10 min job",
                                score: 81)
        ]
        return FocusPlan(primary: primary, next: next, generatedAt: Date(), confidence: .rule)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(eyebrow: "Good evening",
                             title: "Wednesday 9 December",
                             subtitle: "3 due today · 4 events") {
                    EmptyView()
                }
                FocusCard(plan: plan, isRefining: false, onStart: {})
            }
            .padding(Metrics.screenPadding)
        }
        .background(Palette.background)
    }
}
