//
//  FocusView.swift
//  iPhone Organiser
//
//  The deeper view of Freebuff's attention: the plan, the reason, and the
//  context it was built from.
//

import SwiftUI
import SwiftData

struct FocusView: View {

    let tasks: [TaskItem]
    let inbox: [InboxItem]
    let projects: [ProjectItem]

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass

    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var connectors: ConnectorManager
    @EnvironmentObject private var assistant: AssistantService
    @EnvironmentObject private var bridge: FreebuffBridge

    @State private var refinedPlan: FocusPlan?
    @State private var isRefining = false

    private var now: Date { Date() }
    private var isWide: Bool { sizeClass == .regular }

    private var basePlan: FocusPlan {
        FocusEngine.makePlan(tasks: tasks, inbox: inbox, events: connectors.agenda, now: now)
    }

    private var plan: FocusPlan {
        refinedPlan ?? basePlan
    }

    private var contextLines: [FocusContextLine] {
        var lines: [FocusContextLine] = []

        let openCount = tasks.filter { !$0.isCompleted }.count
        lines.append(FocusContextLine(symbol: "checkmark.circle",
                                      title: "\(openCount) open tasks",
                                      detail: "\(tasks.filter { $0.isOverdue(asOf: now) }.count) overdue · \(tasks.filter { $0.isDueThisWeek(asOf: now) && !$0.isCompleted }.count) due this week",
                                      tint: Palette.accent))

        lines.append(FocusContextLine(symbol: "tray.full",
                                      title: "\(inbox.worthReading.count) unread worth reading",
                                      detail: "\(inbox.filter { $0.isVisibleInInbox }.count) items in the inbox",
                                      tint: Palette.mint))

        lines.append(FocusContextLine(symbol: "calendar",
                                      title: "\(FocusEngine.eventsToday(in: FocusContext(now: now, events: connectors.agenda)).count) events today",
                                      detail: gapLine,
                                      tint: Palette.calendarTint))

        lines.append(FocusContextLine(symbol: "bolt.horizontal.circle",
                                      title: "Freebuff bridge \(bridge.status.isReachable ? "on" : "off")",
                                      detail: bridge.status.label,
                                      tint: Palette.violet))

        lines.append(FocusContextLine(symbol: "cpu",
                                      title: "Model \(assistant.connection.isReady ? "connected" : "offline")",
                                      detail: assistant.connection.label,
                                      tint: assistant.connection.isReady ? Palette.mint : Palette.textSecondary))
        return lines
    }

    private var gapLine: String {
        let context = FocusContext(now: now,
                                   candidates: tasks.map { $0.focusCandidate(asOf: now) },
                                   events: connectors.agenda,
                                   unreadCount: inbox.unreadCount)
        if let gap = FocusEngine.nextFreeGap(in: context) {
            let until = gap.nextEventTitle.map { "before \($0)" } ?? "until \(context.dayEndHour):00"
            return "\(gap.minutes) minutes free, \(until)"
        }
        return "No free gap left today"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.sectionGap) {
                ScreenHeader(eyebrow: "Focus",
                             title: "Your next move",
                             subtitle: "Built from deadlines, calendar gaps and unfinished work. Rules run offline; a connected model improves the wording.") {
                    Button {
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
                }

                FocusCard(plan: plan,
                          isRefining: isRefining,
                          onStart: startPrimary)
                    .task(id: basePlan.primary.headline) {
                        await refineIfPossible()
                    }

                if isWide {
                    HStack(alignment: .top, spacing: 22) {
                        planSection
                        contextSection
                    }
                } else {
                    planSection
                    contextSection
                }

                modelCard
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(Palette.background)
    }

    // MARK: - Sections

    private var planSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("The plan", subtitle: "Top three after the card")

            let items = plan.next.isEmpty ? [plan.primary] : plan.next
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .font(Typeface.captionBold)
                            .foregroundStyle(Palette.textTertiary)
                            .frame(width: 16, height: 16)
                            .padding(.top, 2)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.headline)
                                .font(Typeface.subheadline)
                                .foregroundStyle(Palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(item.reason)
                                .font(Typeface.caption)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)

                        if item.kind == .task {
                            Button {
                                open(item)
                            } label: {
                                Image(systemName: "arrow.right.circle")
                                    .foregroundStyle(Palette.accent)
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("Open \(item.headline)")
                        }
                    }
                    .padding(.vertical, 11)

                    if index < items.count - 1 {
                        Divider().background(Palette.stroke)
                    }
                }
            }
            .padding(.horizontal, 14)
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

    private var contextSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("What it saw", subtitle: "All on this iPhone")

            VStack(spacing: 0) {
                ForEach(Array(contextLines.enumerated()), id: \.offset) { index, line in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: line.symbol)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(line.tint)
                            .frame(width: 22, height: 22)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(line.title)
                                .font(Typeface.subheadline)
                                .foregroundStyle(Palette.textPrimary)
                            Text(line.detail)
                                .font(Typeface.caption)
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)

                    if index < contextLines.count - 1 {
                        Divider().background(Palette.stroke)
                    }
                }
            }
            .padding(.horizontal, 14)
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

    private var modelCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "cpu")
                    .foregroundStyle(assistant.connection.isReady ? Palette.mint : Palette.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(assistant.connection.label)
                        .font(Typeface.subheadline)
                        .foregroundStyle(Palette.textPrimary)
                    Text(assistant.connection.isReady
                         ? "The focus card wording is refined by your model when it is reachable."
                         : "Offline rules are in charge. Start Ollama on your Mac to refine the wording.")
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                Button {
                    Task { await refineNow() }
                } label: {
                    Label(isRefining ? "Thinking…" : "Refine now", systemImage: "sparkles")
                }
                .buttonStyle(QuietButtonStyle())
                .disabled(isRefining)

                Button {
                    router.select(.settings)
                } label: {
                    Label("Model settings", systemImage: "gearshape")
                }
                .buttonStyle(QuietButtonStyle())
            }
        }
        .cardStyle()
    }

    // MARK: - Actions

    private func open(_ item: FocusRecommendation) {
        guard let id = item.taskID, let task = tasks.first(where: { $0.id == id }) else { return }
        Haptics.play(.soft)
        router.editingTask = task
    }

    private func startPrimary() {
        open(plan.primary)
    }

    private func refineIfPossible() async {
        if !assistant.connection.isReady {
            await assistant.checkConnection()
        }
        guard assistant.connection.isReady else { return }
        await refineNow()
    }

    private func refineNow() async {
        isRefining = true
        let briefing = Briefing.make(tasks: tasks, inbox: inbox, events: connectors.agenda)
        let refined = await assistant.refineFocus(basePlan, briefing: briefing)
        withAnimation(.easeInOut(duration: 0.25)) {
            refinedPlan = refined
        }
        isRefining = false
        if refined == nil {
            router.showToast("The model did not answer. Rules still work.", symbolName: "cpu")
        }
    }
}

struct FocusContextLine {
    let symbol: String
    let title: String
    let detail: String
    let tint: Color
}
