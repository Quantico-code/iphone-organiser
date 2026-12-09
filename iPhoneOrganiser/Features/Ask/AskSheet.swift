//
//  AskSheet.swift
//  iPhone Organiser
//
//  Chat about your own data. The model lives on your Mac.
//

import SwiftUI
import SwiftData

struct AskSheet: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @EnvironmentObject private var assistant: AssistantService
    @EnvironmentObject private var connectors: ConnectorManager

    @Query private var tasks: [TaskItem]
    @Query private var inbox: [InboxItem]

    @State private var draft = ""
    @State private var showSettings = false
    @FocusState private var inputFocused: Bool

    private var briefing: Briefing {
        Briefing.make(tasks: tasks, inbox: inbox, events: connectors.agenda)
    }

    private let suggestions = [
        "What is due this week?",
        "Summarise my unread mail",
        "What should I do next?",
        "What is overdue?"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                statusBanner

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(assistant.messages) { message in
                                messageBubble(message)
                                    .id(message.id)
                            }

                            if assistant.isThinking {
                                HStack(spacing: 8) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text("Thinking on your Mac…")
                                        .font(Typeface.caption)
                                        .foregroundStyle(Palette.textSecondary)
                                }
                                .padding(.leading, 6)
                                .accessibilityLabel("Waiting for the model")
                            }
                        }
                        .padding(.horizontal, Metrics.screenPadding)
                        .padding(.vertical, 14)
                    }
                    .onChange(of: assistant.messages.count) { _, _ in
                        if let last = assistant.messages.last {
                            withAnimation(.easeOut(duration: 0.25)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                suggestionsBar
                inputBar
            }
            .background(Palette.background)
            .navigationTitle("Ask")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        assistant.clear()
                        Haptics.play(.soft)
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .foregroundStyle(Palette.textSecondary)
                    }
                    .accessibilityLabel("Clear the conversation")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Palette.accent)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task {
            await assistant.checkConnection()
        }
    }

    // MARK: - Status

    private var statusBanner: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    showSettings.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    StatusDot(isOn: assistant.connection.isReady)
                    Text(assistant.connection.label)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                    Spacer(minLength: 0)
                    Image(systemName: showSettings ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Palette.textTertiary)
                }
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.99))
            .accessibilityLabel("Model status: \(assistant.connection.label). Opens model settings.")

            if showSettings {
                VStack(alignment: .leading, spacing: 10) {
                    if case .offline(let reason) = assistant.connection {
                        Text("Why it is offline: \(reason)")
                            .font(Typeface.caption)
                            .foregroundStyle(Palette.rose)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    TextField("Mac address, e.g. http://lucas-mac.local:11434", text: $assistant.hostString)
                        .font(Typeface.callout)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Palette.surfaceSunken)
                        )
                        .accessibilityLabel("Model host address")

                    TextField("Model name, e.g. llama3.2", text: $assistant.modelName)
                        .font(Typeface.callout)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Palette.surfaceSunken)
                        )
                        .accessibilityLabel("Model name")

                    HStack(spacing: 10) {
                        Button {
                            Task { await assistant.checkConnection() }
                        } label: {
                            Label("Test connection", systemImage: "antenna.radiowaves.left.and.right")
                        }
                        .buttonStyle(QuietButtonStyle())

                        Text("Start Ollama on your Mac, then run: ollama serve")
                            .font(Typeface.caption)
                            .foregroundStyle(Palette.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.bottom, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Divider().background(Palette.stroke)
        }
    }

    // MARK: - Messages

    private func messageBubble(_ message: ChatMessage) -> some View {
        HStack {
            if message.role == .user { Spacer(minLength: 40) }

            Text(message.text)
                .font(Typeface.callout)
                .foregroundStyle(message.role == .user ? Color.white : Palette.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(message.role == .user
                              ? AnyShapeStyle(Palette.accentGradient(.dark))
                              : AnyShapeStyle(Palette.surface))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(message.role == .user ? Color.clear : Palette.stroke, lineWidth: 1)
                )
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .accessibilityLabel(message.role == .user ? "You said: \(message.text)" : "Assistant said: \(message.text)")

            if message.role != .user { Spacer(minLength: 40) }
        }
    }

    // MARK: - Suggestions

    private var suggestionsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button {
                        send(suggestion)
                    } label: {
                        Text(suggestion)
                            .font(Typeface.footnote)
                            .foregroundStyle(Palette.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Palette.surface))
                            .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
                    }
                    .buttonStyle(PressableStyle(scale: 0.96))
                    .disabled(assistant.isThinking)
                }
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Input

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("Ask about your week", text: $draft, axis: .vertical)
                .font(Typeface.bodyMedium)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1...4)
                .focused($inputFocused)
                .submitLabel(.send)
                .onSubmit { send(draft) }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Palette.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Palette.stroke, lineWidth: 1)
                )
                .accessibilityLabel("Your question")

            Button {
                send(draft)
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle().fill(draft.trimmingCharacters(in: .whitespaces).isEmpty
                                      ? AnyShapeStyle(Palette.surfaceSunken)
                                      : AnyShapeStyle(Palette.accentGradient(.dark)))
                    )
            }
            .buttonStyle(PressableStyle())
            .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || assistant.isThinking)
            .accessibilityLabel("Send question")
        }
        .padding(.horizontal, Metrics.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(Palette.backgroundDeep)
    }

    private func send(_ text: String) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !assistant.isThinking else { return }
        draft = ""
        Haptics.play(.tap)
        let snapshot = briefing
        Task {
            await assistant.send(question, briefing: snapshot)
        }
    }
}
