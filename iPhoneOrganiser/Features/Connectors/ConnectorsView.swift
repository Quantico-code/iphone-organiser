//
//  ConnectorsView.swift
//  iPhone Organiser
//

import SwiftUI
import SwiftData

struct ConnectorsView: View {

    @Environment(\.modelContext) private var context
    @EnvironmentObject private var connectors: ConnectorManager

    @Query private var accounts: [ConnectorAccount]
    @Query private var inboxItems: [InboxItem]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                intro

                ForEach(ConnectorID.allCases) { id in
                    NavigationLink {
                        ConnectorDetailView(connectorID: id)
                    } label: {
                        connectorRow(id)
                    }
                    .buttonStyle(PressableStyle(scale: 0.99))
                }

                Text("Each connector can be disconnected at any time. Disconnecting stops all reads and brings back the sample rows.")
                    .font(Typeface.caption)
                    .foregroundStyle(Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(Palette.background)
        .navigationTitle("Connectors")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Six sources, one inbox.")
                .font(Typeface.titleSmall)
                .foregroundStyle(Palette.textPrimary)
            Text("Everything starts on sample data, so the app is useful before you connect anything.")
                .font(Typeface.callout)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
    }

    private func connectorRow(_ id: ConnectorID) -> some View {
        let account = accounts.first { $0.connectorID == id.rawValue }
        let isConnected = account?.isConnected ?? false
        let itemCount = inboxItems.filter { id.sources.contains($0.source) && $0.isVisibleInInbox }.count

        return HStack(alignment: .top, spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(id.tint.opacity(0.16))
                Image(systemName: id.symbolName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(id.tint)
            }
            .frame(width: 42, height: 42)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(id.title)
                        .font(Typeface.headline)
                        .foregroundStyle(Palette.textPrimary)
                    if isConnected {
                        Chip(text: "Connected", symbolName: "checkmark", tint: Palette.mint, filled: true)
                    } else {
                        Chip(text: "Sample", tint: Palette.textTertiary)
                    }
                }

                Text(account?.accountLabel ?? id.summarises)
                    .font(Typeface.caption)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(2)

                if itemCount > 0 {
                    Text("\(itemCount) items in the inbox")
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textTertiary)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.textTertiary)
                .padding(.top, 4)
        }
        .cardStyle(padding: 15)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(id.title), \(isConnected ? "connected" : "sample data"). \(id.summarises)")
    }
}

// MARK: - Detail

struct ConnectorDetailView: View {

    let connectorID: ConnectorID

    @Environment(\.modelContext) private var context
    @EnvironmentObject private var connectors: ConnectorManager

    @Query private var accounts: [ConnectorAccount]

    @State private var inputText = ""
    @State private var showDisconnect = false
    @State private var didLoadInput = false

    private var account: ConnectorAccount? {
        accounts.first { $0.connectorID == connectorID.rawValue }
    }

    private var isConnected: Bool { account?.isConnected ?? false }
    private var isBusy: Bool { connectors.isBusy(connectorID) }
    private var info: ConnectorInfo { connectorID.info }

    private var needsInput: Bool {
        connectorID == .notion || connectorID == .rss || connectorID == .schoolFeed
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                statusCard
                if needsInput { inputCard }
                if connectorID == .github && connectors.githubUserCode != nil { deviceCodeCard }
                if let error = connectors.error(for: connectorID) { errorCard(error) }
                readingsCard
                setupCard
            }
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(Palette.background)
        .navigationTitle(connectorID.title)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Disconnect \(connectorID.title)?",
                            isPresented: $showDisconnect,
                            titleVisibility: .visible) {
            Button("Disconnect", role: .destructive) {
                Task { await connectors.disconnect(connectorID, in: context) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The app stops reading this source and shows sample data again.")
        }
        .onAppear(perform: loadInputIfNeeded)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(connectorID.tint.opacity(0.18))
                    Image(systemName: connectorID.symbolName)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(connectorID.tint)
                }
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(connectorID.title)
                        .font(Typeface.titleSmall)
                        .foregroundStyle(Palette.textPrimary)
                    Text(info.tagline)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Status

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 9) {
                StatusDot(isOn: isConnected)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isConnected ? "Connected" : "Showing sample data")
                        .font(Typeface.subheadline)
                        .foregroundStyle(Palette.textPrimary)
                    Text(statusDetail)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            if let hint = connectors.provider(for: connectorID).configurationHint {
                Text(hint)
                    .font(Typeface.caption)
                    .foregroundStyle(Palette.amber)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if isBusy {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Working…")
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }

            HStack(spacing: 10) {
                if isConnected {
                    Button {
                        Task { await connectors.sync(connectorID, in: context) }
                    } label: {
                        Label("Sync now", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                    .disabled(isBusy)

                    Button {
                        showDisconnect = true
                    } label: {
                        Label("Disconnect", systemImage: "xmark.circle")
                    }
                    .buttonStyle(QuietButtonStyle())
                    .disabled(isBusy)
                } else {
                    Button {
                        Task { await connectors.connect(connectorID, in: context) }
                    } label: {
                        Label(connectTitle, systemImage: "link")
                    }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                    .disabled(isBusy)
                    .accessibilityHint("Starts the sign in for this connector")
                }
            }
        }
        .cardStyle()
    }

    private var statusDetail: String {
        if isConnected {
            let label = account?.accountLabel ?? "Signed in"
            if let lastSync = account?.lastSyncAt ?? nil {
                return "\(label) · synced \(DateText.relativeShort(for: lastSync))"
            }
            return label
        }
        return "Not connected. \(connectorID.info.reads.count) kinds of data will appear once you connect."
    }

    private var connectTitle: String {
        switch connectorID {
        case .microsoft: return "Sign in with Microsoft"
        case .github: return "Sign in with GitHub"
        case .reminders: return "Allow on this iPhone"
        case .notion: return "Connect with token"
        case .rss: return "Connect feeds"
        case .schoolFeed: return "Connect feed"
        }
    }

    // MARK: - Input

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(inputTitle, subtitle: inputHint)

            if connectorID == .rss {
                TextEditor(text: $inputText)
                    .font(Typeface.callout)
                    .foregroundStyle(Palette.textPrimary)
                    .frame(minHeight: 90)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Palette.surfaceSunken)
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .accessibilityLabel("Feed addresses, one per line")
            } else {
                TextField(inputPlaceholder, text: $inputText)
                    .font(Typeface.callout)
                    .foregroundStyle(Palette.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(connectorID == .notion ? .default : .URL)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Palette.surfaceSunken)
                    )
                    .accessibilityLabel(inputTitle)
            }

            Text("Stored in the iPhone Keychain. You can remove it by disconnecting.")
                .font(Typeface.caption)
                .foregroundStyle(Palette.textTertiary)
        }
        .cardStyle()
        .onChange(of: inputText) { _, newValue in
            connectors.updateInput(newValue, for: connectorID)
        }
    }

    private var inputTitle: String {
        switch connectorID {
        case .notion: return "Integration token"
        case .rss: return "Feeds"
        case .schoolFeed: return "Assignments feed"
        default: return "Details"
        }
    }

    private var inputHint: String {
        switch connectorID {
        case .notion: return "Starts with secret_ and is made at notion.so/my-integrations."
        case .rss: return "One address per line."
        case .schoolFeed: return "A JSON list with title, due and course."
        default: return ""
        }
    }

    private var inputPlaceholder: String {
        switch connectorID {
        case .notion: return "secret_…"
        case .schoolFeed: return "https://school.example/assignments.json"
        default: return ""
        }
    }

    private func loadInputIfNeeded() {
        guard !didLoadInput else { return }
        didLoadInput = true
        switch connectorID {
        case .notion:
            inputText = ""
        case .rss:
            inputText = connectors.rss.feeds.joined(separator: "\n")
        case .schoolFeed:
            inputText = connectors.school.feedURLString ?? ""
        default:
            inputText = ""
        }
    }

    // MARK: - Device code

    private var deviceCodeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("GitHub sign in", subtitle: "Enter this code on GitHub")

            Text(connectors.githubUserCode ?? "----")
                .font(.system(size: 34, weight: .bold, design: .monospaced))
                .tracking(4)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityLabel("GitHub code \(connectors.githubUserCode ?? "")")

            Text("Open github.com/login/device and type the code. This screen updates when GitHub answers.")
                .font(Typeface.caption)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button {
                    connectors.copyGitHubCode()
                } label: {
                    Label("Copy code", systemImage: "doc.on.doc")
                }
                .buttonStyle(QuietButtonStyle())

                if let url = connectors.githubVerificationURL {
                    Link(destination: url) {
                        Text("Open GitHub")
                            .font(Typeface.subheadline)
                            .foregroundStyle(Palette.textSecondary)
                            .padding(.vertical, 9)
                            .padding(.horizontal, 14)
                            .background(Capsule().fill(Palette.surfaceSunken))
                            .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
                    }
                }
            }
        }
        .cardStyle()
    }

    // MARK: - Privacy and setup

    private var readingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("What data we read")

            VStack(alignment: .leading, spacing: 8) {
                ForEach(info.reads, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Palette.mint)
                            .padding(.top, 4)
                            .accessibilityHidden(true)
                        Text(line)
                            .font(Typeface.caption)
                            .foregroundStyle(Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Divider().background(Palette.stroke)

            Text("What we do not read")
                .font(Typeface.captionBold)
                .foregroundStyle(Palette.textPrimary)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(info.doesNotRead, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Palette.textTertiary)
                            .padding(.top, 4)
                            .accessibilityHidden(true)
                        Text(line)
                            .font(Typeface.caption)
                            .foregroundStyle(Palette.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let docs = info.docsURL {
                Link(destination: docs) {
                    HStack(spacing: 5) {
                        Text("Developer documentation")
                        Image(systemName: "arrow.up.right.square")
                    }
                    .font(Typeface.caption)
                    .foregroundStyle(Palette.accent)
                }
            }
        }
        .cardStyle()
    }

    private var setupCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("How to set it up")

            ForEach(Array(info.setupSteps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 9) {
                    Text("\(index + 1)")
                        .font(Typeface.captionBold)
                        .foregroundStyle(Palette.accent)
                        .frame(width: 16, height: 16)
                        .padding(.top, 1)
                        .accessibilityHidden(true)
                    Text(step)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .cardStyle()
    }

    private func errorCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundStyle(Palette.amber)
                .padding(.top, 2)
                .accessibilityHidden(true)
            Text(message)
                .font(Typeface.caption)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle(padding: 14)
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .strokeBorder(Palette.amber.opacity(0.35), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}
