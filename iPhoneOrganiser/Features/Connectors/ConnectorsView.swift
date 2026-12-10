//
//  ConnectorsView.swift
//  iPhone Organiser
//
//  Connect the real services: Outlook, Teams and Calendar through Microsoft
//  Graph; GitHub; Apple Reminders and Calendar; Notion; RSS; a school feed.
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
            VStack(alignment: .leading, spacing: 14) {
                intro

                ForEach(ConnectorID.allCases) { id in
                    NavigationLink {
                        ConnectorDetailView(connectorID: id)
                    } label: {
                        connectorRow(id)
                    }
                    .buttonStyle(PressableStyle(scale: 0.99))
                }

                Text("Each service can be disconnected at any time. Disconnecting stops all reads and removes the items it brought in.")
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
        .refreshable {
            await connectors.syncAll(in: context)
        }
        .navigationTitle("Connections")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Connect what you use")
                .font(Typeface.titleSmall)
                .foregroundStyle(Palette.textPrimary)
            Text("Every row below is a real connection. The app shows nothing until you connect a service, then it shows your own mail, issues, reminders and deadlines.")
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
            BrandMark(brand: id.brand, size: 44)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(id.title)
                        .font(Typeface.headline)
                        .foregroundStyle(Palette.textPrimary)
                    if isConnected {
                        Chip(text: "Connected", symbolName: "checkmark", tint: Palette.mint, filled: true)
                    }
                }

                Text(statusLine(account: account, isConnected: isConnected, id: id))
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
        .accessibilityLabel("\(id.title), \(isConnected ? "connected" : "not connected"). \(id.summarises)")
    }

    private func statusLine(account: ConnectorAccount?, isConnected: Bool, id: ConnectorID) -> String {
        guard isConnected else { return id.summarises }
        let label = account?.accountLabel ?? "Connected"
        if let synced = account?.lastSyncAt {
            return "\(label) · synced \(DateText.relativeShort(for: synced))"
        }
        return label
    }
}

// MARK: - Detail

struct ConnectorDetailView: View {

    let connectorID: ConnectorID

    @Environment(\.modelContext) private var context
    @EnvironmentObject private var connectors: ConnectorManager

    @Query private var accounts: [ConnectorAccount]

    @State private var inputText = ""
    @State private var tokenText = ""
    @State private var microsoftClientID = ""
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
                if connectorID == .microsoft { microsoftAppCard }
                if connectorID == .github { githubSignInCard }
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
            Text("The app stops reading this service and removes the items it brought in.")
        }
        .onAppear(perform: loadInputIfNeeded)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 13) {
            BrandMark(brand: connectorID.brand, size: 54)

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

    // MARK: - Status

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 9) {
                StatusDot(isOn: isConnected)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isConnected ? "Connected" : "Not connected")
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
                } else if connectorID != .github {
                    Button {
                        Task { await connectors.connect(connectorID, in: context) }
                    } label: {
                        Label(connectTitle, systemImage: "link")
                    }
                    .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                    .disabled(isBusy)
                    .accessibilityHint("Starts the real sign in for this service")
                }
            }
        }
        .cardStyle()
    }

    private var statusDetail: String {
        if isConnected {
            let label = account?.accountLabel ?? "Signed in"
            if let lastSync = account?.lastSyncAt {
                return "\(label) · synced \(DateText.relativeShort(for: lastSync))"
            }
            return label
        }
        return "Connect to read \(connectorID.info.reads.count) kinds of your own data."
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

    // MARK: - Microsoft app registration

    private var microsoftAppCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("App registration", subtitle: "Free to make, about five minutes")

            TextField("Application (client) ID", text: $microsoftClientID)
                .font(Typeface.callout)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Palette.surfaceSunken)
                )
                .accessibilityLabel("Microsoft application client ID")

            HStack(spacing: 10) {
                Button {
                    UserDefaults.standard.set(microsoftClientID.trimmingCharacters(in: .whitespacesAndNewlines),
                                              forKey: AppConfig.Microsoft.clientIDKey)
                    Haptics.play(.success)
                    Task { await connectors.refreshAgenda() }
                } label: {
                    Label("Save app ID", systemImage: "checkmark")
                }
                .buttonStyle(QuietButtonStyle())
                .disabled(microsoftClientID.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Text("Add this redirect URI to the app registration: \(AppConfig.Microsoft.redirectURI)\n\nIn Entra ID, open App registrations → your app → Authentication → Add platform → iOS/macOS, then paste the URI. Add Mail.Read, Calendars.Read, Chat.Read and User.Read as delegated permissions.")
                .font(Typeface.caption)
                .foregroundStyle(Palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle()
        .onAppear {
            if microsoftClientID.isEmpty {
                microsoftClientID = AppConfig.Microsoft.clientIDOverride ?? ""
            }
        }
    }

    // MARK: - GitHub sign in

    private var githubSignInCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("Sign in", subtitle: "A token takes about a minute to make")

            HStack(spacing: 8) {
                Image(systemName: "key.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
                SecureField("ghp_… or github_pat_…", text: $tokenText)
                    .font(Typeface.callout)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.password)
                    .accessibilityLabel("GitHub personal access token")
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Palette.surfaceSunken)
            )

            HStack(spacing: 10) {
                Button {
                    Haptics.play(.tap)
                    Task { await connectors.connectGitHub(withToken: tokenText, in: context) }
                } label: {
                    Label(isBusy ? "Checking…" : "Connect with token", systemImage: "checkmark.seal")
                }
                .buttonStyle(PrimaryButtonStyle(fullWidth: false))
                .disabled(isBusy || tokenText.trimmingCharacters(in: .whitespaces).isEmpty)

                if let url = URL(string: "https://github.com/settings/tokens/new?scopes=repo,notifications&description=Organiser%20on%20iPhone") {
                    Link(destination: url) {
                        Text("Make a token")
                            .font(Typeface.subheadline)
                            .foregroundStyle(Palette.textSecondary)
                            .padding(.vertical, 9)
                            .padding(.horizontal, 14)
                            .background(Capsule().fill(Palette.surfaceSunken))
                            .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
                    }
                }
            }

            Text("Create a fine-grained or classic token with repo and notifications access. The token is kept in the iPhone Keychain.")
                .font(Typeface.caption)
                .foregroundStyle(Palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle()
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
