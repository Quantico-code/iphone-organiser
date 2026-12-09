//
//  InboxView.swift
//  iPhone Organiser
//
//  Everything that arrived, from every connector, in one list.
//

import SwiftUI
import SwiftData
import UIKit

struct InboxView: View {

    let items: [InboxItem]
    let projects: [ProjectItem]

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var connectors: ConnectorManager
    @EnvironmentObject private var bridge: FreebuffBridge

    @State private var filter: InboxFilter = .all
    @State private var selectedItem: InboxItem?
    @State private var snoozeTarget: InboxItem?
    @State private var showPasteHint = false

    private var visibleItems: [InboxItem] {
        items
            .filter { $0.isVisibleInInbox }
            .filter { item in
                switch filter {
                case .all: return true
                case .unread: return !item.isRead
                case .source(let source): return item.source == source
                }
            }
            .sorted { $0.receivedAt > $1.receivedAt }
    }

    private var unreadCount: Int {
        items.filter { $0.isVisibleInInbox && !$0.isRead }.count
    }

    private var availableSources: [InboxSource] {
        let present = Set(items.filter { $0.isVisibleInInbox }.map { $0.source })
        return InboxSource.allCases.filter { present.contains($0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            filterBar
            list
        }
        .background(Palette.background)
        .sheet(item: $selectedItem) { item in
            InboxDetailView(item: item)
        }
        .confirmationDialog("Snooze until",
                            isPresented: Binding(get: { snoozeTarget != nil },
                                                 set: { if !$0 { snoozeTarget = nil } }),
                            titleVisibility: .visible) {
            ForEach(InboxService.snoozeOptions(), id: \.1) { option in
                Button(option.0) {
                    if let item = snoozeTarget {
                        InboxService.snooze(item, until: option.1, context: context)
                    }
                    snoozeTarget = nil
                }
            }
            Button("Cancel", role: .cancel) { snoozeTarget = nil }
        } message: {
            Text(snoozeTarget?.title ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        ScreenHeader(eyebrow: "Inbox",
                     title: unreadCount == 0 ? "You are up to date" : "\(unreadCount) unread",
                     subtitle: "\(items.filter { $0.isVisibleInInbox }.count) items from \(availableSources.count) connectors") {
            HStack(spacing: 8) {
                Button {
                    pasteFromClipboard()
                } label: {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Palette.surfaceSunken))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Paste from clipboard")
                .accessibilityHint("Turns copied text into a task")

                Button {
                    Haptics.play(.tap)
                    Task {
                        let added = await bridge.pull(context: context)
                        if added > 0 {
                            router.showToast("\(added) from Freebuff", symbolName: "bolt.horizontal.fill")
                        } else {
                            router.showToast("No new Freebuff items", symbolName: "bolt.horizontal")
                        }
                    }
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Palette.accent.opacity(0.14)))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Check the Freebuff bridge for new items")
            }
        }
        .padding(.horizontal, Metrics.screenPadding)
        .padding(.top, 12)
        .padding(.bottom, 12)
    }

    // MARK: - Filters

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(.all, label: "All", count: nil)
                filterChip(.unread, label: "Unread", count: unreadCount)
                ForEach(availableSources) { source in
                    filterChip(.source(source), label: source.title, count: nil)
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.bottom, 12)
        }
        .scrollClipDisabled()
    }

    private func filterChip(_ value: InboxFilter, label: String, count: Int?) -> some View {
        let isSelected = filter == value
        return Button {
            Haptics.play(.selection)
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                filter = value
            }
        } label: {
            HStack(spacing: 5) {
                Text(label)
                    .font(Typeface.footnote)
                if let count = count, count > 0 {
                    Text("\(count)")
                        .font(Typeface.captionBold)
                        .monospacedDigit()
                        .opacity(0.8)
                }
            }
            .foregroundStyle(isSelected ? Palette.background : Palette.textSecondary)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(isSelected ? Palette.textPrimary : Palette.surface)
            )
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Palette.stroke, lineWidth: 1))
        }
        .buttonStyle(PressableStyle(scale: 0.95))
        .accessibilityLabel(count.map { "\(label), \($0) items" } ?? label)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - List

    private var list: some View {
        Group {
            if visibleItems.isEmpty {
                ScrollView {
                    EmptyStateView(symbolName: filter == .unread ? "checkmark.circle" : "tray",
                                   title: filter == .unread ? "Nothing unread" : "The inbox is empty",
                                   message: filter == .unread
                                   ? "Every item has been read or filed."
                                   : "Connect a connector in Settings, or pull items from Freebuff.")
                    .padding(.top, 40)
                }
            } else {
                List {
                    ForEach(visibleItems) { item in
                        InboxRow(item: item)
                            .listRowInsets(EdgeInsets(top: 0, leading: Metrics.screenPadding, bottom: 0, trailing: Metrics.screenPadding))
                            .listRowBackground(Palette.background)
                            .listRowSeparatorTint(Palette.stroke)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                Haptics.play(.soft)
                                InboxService.markRead(item, context: context)
                                selectedItem = item
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                Button {
                                    fileAsTask(item)
                                } label: {
                                    Label("Task", systemImage: "checkmark.circle.fill")
                                }
                                .tint(Palette.accent)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button {
                                    InboxService.archive(item, context: context)
                                    router.showToast("Archived", symbolName: "archivebox.fill")
                                } label: {
                                    Label("Archive", systemImage: "archivebox.fill")
                                }
                                .tint(Palette.textSecondary)

                                Button {
                                    Haptics.play(.soft)
                                    snoozeTarget = item
                                } label: {
                                    Label("Snooze", systemImage: "clock.arrow.circlepath")
                                }
                                .tint(Palette.amber)
                            }
                            .contextMenu {
                                Button {
                                    fileAsTask(item)
                                } label: {
                                    Label("File as task", systemImage: "checkmark.circle")
                                }
                                Button {
                                    snoozeTarget = item
                                } label: {
                                    Label("Snooze", systemImage: "clock")
                                }
                                if let url = item.url {
                                    Link(destination: url) {
                                        Label("Open in \(item.source.title)", systemImage: "arrow.up.right.square")
                                    }
                                }
                                Button(role: .destructive) {
                                    InboxService.archive(item, context: context)
                                } label: {
                                    Label("Archive", systemImage: "archivebox")
                                }
                            }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Palette.background)
                .scrollIndicators(.hidden)
            }
        }
    }

    // MARK: - Actions

    private func fileAsTask(_ item: InboxItem) {
        let task = InboxService.fileAsTask(item, context: context, projects: projects)
        router.showToast("Filed: \(task.title)", symbolName: "checkmark.circle.fill")
    }

    private func pasteFromClipboard() {
        guard let text = UIPasteboard.general.string?
            .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            router.showToast("The clipboard is empty", symbolName: "doc.on.clipboard")
            return
        }
        if let request = QuickAddParser.parse(text: text) {
            Haptics.play(.tap)
            router.openQuickAdd(prefill: request)
        }
    }
}

// MARK: - Filters

enum InboxFilter: Equatable {
    case all
    case unread
    case source(InboxSource)
}

// MARK: - Row

struct InboxRow: View {
    let item: InboxItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            SourceBadge(source: item.source, size: 38)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(Typeface.bodyMedium)
                    .foregroundStyle(item.isRead ? Palette.textSecondary : Palette.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if !item.summary.isEmpty {
                    Text(item.summary)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Text(item.source.title)
                    Text("·")
                    Text(item.timeLabel)
                    if item.isSample {
                        Text("·")
                        Text("sample")
                            .foregroundStyle(Palette.textTertiary)
                    }
                }
                .font(Typeface.caption)
                .foregroundStyle(Palette.textTertiary)
            }

            Spacer(minLength: 4)

            if !item.isRead {
                Circle()
                    .fill(Palette.accent)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Opens the item")
    }

    private var accessibilityText: String {
        var parts = [item.isRead ? "" : "Unread", item.title, "from \(item.source.title)", item.timeLabel]
        if !item.summary.isEmpty { parts.append(item.summary) }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
