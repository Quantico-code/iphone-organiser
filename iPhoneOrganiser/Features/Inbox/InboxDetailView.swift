//
//  InboxDetailView.swift
//  iPhone Organiser
//

import SwiftUI
import SwiftData

struct InboxDetailView: View {

    let item: InboxItem

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var router: AppRouter

    @Query(sort: \ProjectItem.sortIndex) private var projects: [ProjectItem]

    @State private var showSnooze = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 12) {
                        SourceBadge(source: item.source, size: 46)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.source.title)
                                .font(Typeface.captionBold)
                                .tracking(0.8)
                                .foregroundStyle(Palette.textTertiary)
                            Text(item.kind.label)
                                .font(Typeface.subheadline)
                                .foregroundStyle(Palette.textSecondary)
                        }
                        Spacer(minLength: 0)
                        Text(item.timeLabel)
                            .font(Typeface.caption)
                            .foregroundStyle(Palette.textTertiary)
                    }

                    Text(item.title)
                        .font(Typeface.title)
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !item.authorName.isEmpty {
                        Text("From \(item.authorName)")
                            .font(Typeface.subheadline)
                            .foregroundStyle(Palette.textSecondary)
                    }

                    if !item.summary.isEmpty {
                        Text(item.summary)
                            .font(Typeface.callout)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !item.body.isEmpty {
                        Text(item.body)
                            .font(Typeface.body)
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous)
                                    .fill(Palette.surfaceSunken)
                            )
                    }

                    if item.isSample {
                        Text("This is sample data. Connect \(item.source.connector?.title ?? "the connector") to see your own.")
                            .font(Typeface.caption)
                            .foregroundStyle(Palette.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let url = item.url {
                        Link(destination: url) {
                            HStack(spacing: 6) {
                                Text("Open in \(item.source.title)")
                                Image(systemName: "arrow.up.right.square")
                            }
                            .font(Typeface.subheadline)
                            .foregroundStyle(Palette.accent)
                        }
                        .accessibilityLabel("Open this item in \(item.source.title)")
                    }

                    Spacer(minLength: 8)

                    VStack(spacing: 10) {
                        Button {
                            let task = InboxService.fileAsTask(item, context: context, projects: projects)
                            router.showToast("Filed: \(task.title)", symbolName: "checkmark.circle.fill")
                            dismiss()
                        } label: {
                            Label("File as task", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityHint("Creates a task from this item and archives it")

                        HStack(spacing: 10) {
                            Button {
                                showSnooze = true
                            } label: {
                                Label("Snooze", systemImage: "clock.arrow.circlepath")
                            }
                            .buttonStyle(QuietButtonStyle())

                            Button {
                                InboxService.archive(item, context: context)
                                dismiss()
                            } label: {
                                Label("Archive", systemImage: "archivebox")
                            }
                            .buttonStyle(QuietButtonStyle())
                        }
                    }
                }
                .padding(Metrics.screenPadding)
            }
            .background(Palette.background)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Palette.accent)
                }
            }
            .confirmationDialog("Snooze until", isPresented: $showSnooze, titleVisibility: .visible) {
                ForEach(InboxService.snoozeOptions(), id: \.1) { option in
                    Button(option.0) {
                        InboxService.snooze(item, until: option.1, context: context)
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            InboxService.markRead(item, context: context)
        }
    }
}
