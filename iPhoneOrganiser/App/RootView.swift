//
//  RootView.swift
//  iPhone Organiser
//
//  The shell: one content area, a custom tab bar, a floating quick add button
//  and the global sheets.
//

import SwiftUI
import SwiftData

struct RootView: View {

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.scenePhase) private var scenePhase

    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var connectors: ConnectorManager
    @EnvironmentObject private var bridge: FreebuffBridge
    @EnvironmentObject private var assistant: AssistantService

    @Query(sort: \TaskItem.createdAt, order: .reverse) private var tasks: [TaskItem]
    @Query(sort: \InboxItem.receivedAt, order: .reverse) private var inbox: [InboxItem]
    @Query(sort: \ProjectItem.sortIndex) private var projects: [ProjectItem]

    @State private var didStart = false

    private var isWide: Bool { sizeClass == .regular }

    private var unreadCount: Int {
        inbox.filter { $0.isVisibleInInbox && !$0.isRead }.count
    }

    private var showsAddButton: Bool {
        router.tab == .today || router.tab == .inbox || router.tab == .tasks
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Palette.background.ignoresSafeArea()

            content
                .frame(maxWidth: isWide ? 860 : .infinity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .safeAreaInset(edge: .bottom) {
                    Color.clear.frame(height: Metrics.tabBarHeight)
                }

            CustomTabBar(selection: Binding(get: { router.tab },
                                            set: { router.select($0) }),
                         unreadCount: unreadCount,
                         usesFullWidth: !isWide)
                .frame(maxWidth: .infinity)

            if showsAddButton {
                HStack {
                    Spacer()
                    FloatingAddButton {
                        router.openQuickAdd()
                    }
                    .padding(.trailing, isWide ? 40 : 22)
                }
                .padding(.bottom, Metrics.tabBarHeight + 18)
                .transition(.scale.combined(with: .opacity))
            }

            if let toast = router.toast {
                VStack {
                    ToastBanner(toast: toast)
                        .padding(.top, 8)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: router.toast)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: showsAddButton)
        .dynamicTypeSize(.small ... .accessibility1)
        .onOpenURL { url in
            handleIncoming(url: url)
        }
        .sheet(isPresented: $router.showingQuickAdd) {
            QuickAddView(prefill: router.prefill)
        }
        .sheet(isPresented: $router.showingAsk) {
            AskSheet()
        }
        .sheet(item: $router.editingTask) { task in
            TaskEditorView(task: task)
        }
        .task {
            startIfNeeded()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {
                await bridge.refreshStatus()
                await connectors.refreshAgenda()
            }
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        Group {
            switch router.tab {
            case .today:
                TodayView(tasks: tasks, inbox: inbox, projects: projects)
                    .transition(.opacity)
            case .inbox:
                InboxView(items: inbox, projects: projects)
                    .transition(.opacity)
            case .tasks:
                TasksView(tasks: tasks, projects: projects)
                    .transition(.opacity)
            case .focus:
                FocusView(tasks: tasks, inbox: inbox, projects: projects)
                    .transition(.opacity)
            case .settings:
                SettingsView()
                    .transition(.opacity)
            }
        }
    }

    // MARK: - Start-up

    private func startIfNeeded() {
        guard !didStart else { return }
        didStart = true
        SeedData.seedIfNeeded(context: context)
        connectors.attach(context)
        Task {
            await connectors.syncIfStale(in: context)
            await connectors.refreshAgenda()
            await bridge.refreshStatus()
            await assistant.checkConnection()
        }
    }

    // MARK: - Intake

    private func handleIncoming(url: URL) {
        guard url.scheme?.lowercased() == AppConfig.urlScheme else { return }

        if let request = QuickAddParser.parse(url: url) {
            if let task = InboxService.addTask(from: request,
                                               context: context,
                                               projects: projects) {
                router.showToast("Added “\(task.title)”", symbolName: "plus.circle.fill")
            }
            return
        }

        switch (url.host ?? "").lowercased() {
        case "inbox":
            router.select(.inbox)
        case "tasks":
            router.select(.tasks)
        case "focus":
            router.select(.focus)
        case "ask":
            router.showingAsk = true
        case "settings", "connectors":
            router.select(.settings)
        default:
            router.showToast("That link is not one I know.", symbolName: "questionmark.circle")
        }
    }
}

// MARK: - Toast

struct ToastBanner: View {
    let toast: ToastMessage

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: toast.symbolName)
                .foregroundStyle(Palette.mint)
            Text(toast.text)
                .font(Typeface.subheadline)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            Capsule(style: .continuous)
                .fill(Palette.surfaceRaised)
                .shadow(color: Color.black.opacity(0.3), radius: 14, x: 0, y: 6)
        )
        .overlay(Capsule(style: .continuous).strokeBorder(Palette.stroke, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Screen header

/// The large, hand-set header each screen uses instead of a navigation title.
struct ScreenHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(eyebrow.uppercased())
                    .font(Typeface.captionBold)
                    .tracking(1.1)
                    .foregroundStyle(Palette.textTertiary)
                Text(title)
                    .font(Typeface.display)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(Typeface.callout)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing()
        }
    }
}
