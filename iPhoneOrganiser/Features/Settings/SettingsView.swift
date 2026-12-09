//
//  SettingsView.swift
//  iPhone Organiser
//

import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass

    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var bridge: FreebuffBridge
    @EnvironmentObject private var assistant: AssistantService
    @EnvironmentObject private var connectors: ConnectorManager
    @EnvironmentObject private var router: AppRouter

    @Query private var accounts: [ConnectorAccount]

    @State private var bridgeDraft: String = ""
    @State private var didLoadBridgeDraft = false

    private var isWide: Bool { sizeClass == .regular }

    private var connectedCount: Int {
        accounts.filter { $0.isConnected }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.sectionGap) {
                    ScreenHeader(eyebrow: "Settings",
                                 title: "Make it yours",
                                 subtitle: "Connectors, Freebuff and your model, all in one place.") {
                        EmptyView()
                    }

                    appearanceCard
                    connectorsCard

                    if isWide {
                        HStack(alignment: .top, spacing: 22) {
                            VStack(alignment: .leading, spacing: Metrics.sectionGap) {
                                freebuffCard
                            }
                            VStack(alignment: .leading, spacing: Metrics.sectionGap) {
                                modelCard
                                intakeCard
                            }
                        }
                    } else {
                        freebuffCard
                        modelCard
                        intakeCard
                    }

                    aboutCard
                }
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(Palette.background)
            .onAppear {
                if !didLoadBridgeDraft {
                    bridgeDraft = bridge.baseURLString
                    didLoadBridgeDraft = true
                }
            }
        }
    }

    // MARK: - Appearance

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Appearance", subtitle: "Dark by default")

            HStack(spacing: 8) {
                ForEach(AppearanceMode.allCases) { mode in
                    Button {
                        Haptics.play(.selection)
                        withAnimation(.easeInOut(duration: 0.25)) {
                            theme.appearance = mode
                        }
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: mode.symbolName)
                                .font(.system(size: 16, weight: .semibold))
                            Text(mode.title)
                                .font(Typeface.caption)
                        }
                        .foregroundStyle(theme.appearance == mode ? Palette.background : Palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: Metrics.smallRadius, style: .continuous)
                                .fill(theme.appearance == mode ? Palette.textPrimary : Palette.surfaceSunken)
                        )
                    }
                    .buttonStyle(PressableStyle(scale: 0.96))
                    .accessibilityLabel(mode.title)
                    .accessibilityAddTraits(theme.appearance == mode ? [.isButton, .isSelected] : .isButton)
                }
            }

            Text("Text follows your iPhone's text size setting, and grows up to the largest accessibility sizes.")
                .font(Typeface.caption)
                .foregroundStyle(Palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle()
    }

    // MARK: - Connectors

    private var connectorsCard: some View {
        NavigationLink {
            ConnectorsView()
        } label: {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Palette.accent.opacity(0.16))
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                }
                .frame(width: 38, height: 38)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Connectors")
                        .font(Typeface.headline)
                        .foregroundStyle(Palette.textPrimary)
                    Text(connectedCount == 0
                         ? "\(ConnectorID.allCases.count) available, all showing sample data"
                         : "\(connectedCount) connected · \(ConnectorID.allCases.count - connectedCount) on sample data")
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
            }
            .cardStyle()
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.99))
        .accessibilityLabel("Connectors, \(connectedCount) connected")
    }

    // MARK: - Freebuff

    private var freebuffCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Freebuff", subtitle: "The bridge between your Mac and this app") {
                Button {
                    Task { await bridge.refreshStatus() }
                } label: {
                    Text("Check")
                        .font(Typeface.footnote)
                        .foregroundStyle(Palette.accent)
                }
                .accessibilityLabel("Check the Freebuff bridge now")
            }

            HStack(spacing: 10) {
                StatusDot(isOn: bridge.status.isReachable)
                VStack(alignment: .leading, spacing: 2) {
                    Text(bridge.status.label)
                        .font(Typeface.subheadline)
                        .foregroundStyle(Palette.textPrimary)
                    Text(bridgeDetail)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            TextField("http://your-mac.local:7317", text: $bridgeDraft)
                .font(Typeface.callout)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Palette.surfaceSunken)
                )
                .accessibilityLabel("Freebuff bridge address")

            HStack(spacing: 10) {
                Button {
                    bridge.baseURLString = bridgeDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    Task { await bridge.refreshStatus() }
                } label: {
                    Label("Save and check", systemImage: "checkmark")
                }
                .buttonStyle(QuietButtonStyle())

                Button {
                    Task {
                        let added = await bridge.pull(context: context)
                        router.showToast(added > 0 ? "\(added) items from Freebuff" : "Nothing waiting",
                                         symbolName: "bolt.horizontal.fill")
                    }
                } label: {
                    Label("Pull now", systemImage: "arrow.down.circle")
                }
                .buttonStyle(QuietButtonStyle())
            }

            Text("Freebuff pushes items to \(AppConfig.Bridge.defaultBaseURL)\(AppConfig.Bridge.itemsPath) or opens \(AppConfig.urlScheme)://add?title=…. Both are described in README.md.")
                .font(Typeface.caption)
                .foregroundStyle(Palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle()
    }

    private var bridgeDetail: String {
        if let checked = bridge.lastChecked {
            return "Last checked \(DateText.relativeShort(for: checked))"
        }
        return "Tap Check to see if your Mac is awake."
    }

    // MARK: - Model

    private var modelCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Assistant model", subtitle: "Ollama on your Mac, over the LAN")

            HStack(spacing: 10) {
                StatusDot(isOn: assistant.connection.isReady)
                Text(assistant.connection.label)
                    .font(Typeface.subheadline)
                    .foregroundStyle(Palette.textPrimary)
                Spacer(minLength: 0)
                Button {
                    Task { await assistant.checkConnection() }
                } label: {
                    Text("Test")
                        .font(Typeface.footnote)
                        .foregroundStyle(Palette.accent)
                }
                .accessibilityLabel("Test the model connection")
            }

            TextField("http://your-mac.local:11434", text: $assistant.hostString)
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

            TextField("llama3.2", text: $assistant.modelName)
                .font(Typeface.callout)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Palette.surfaceSunken)
                )
                .accessibilityLabel("Model name")

            Text("With no model, Focus still works from offline rules and Ask answers from your data with clear wording.")
                .font(Typeface.caption)
                .foregroundStyle(Palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardStyle()
    }

    // MARK: - Intake

    private var intakeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Quick add from anywhere", subtitle: "Links, clipboard and the share sheet")

            SettingsRow(symbolName: "link", title: "URL scheme", subtitle: "\(AppConfig.urlScheme)://add?title=Essay&due=tomorrow") {
                Button {
                    UIPasteboard.general.string = "\(AppConfig.urlScheme)://add?title=Essay%20plan&due=tomorrow&project=School&priority=high"
                    router.showToast("Example link copied", symbolName: "link")
                } label: {
                    Text("Copy")
                        .font(Typeface.footnote)
                        .foregroundStyle(Palette.accent)
                }
                .accessibilityLabel("Copy an example quick add link")
            }

            Divider().background(Palette.stroke)

            SettingsRow(symbolName: "doc.on.clipboard", title: "Clipboard", subtitle: "Copy any text, then paste it in the Inbox.") {
                EmptyView()
            }

            Divider().background(Palette.stroke)

            SettingsRow(symbolName: "square.and.arrow.up", title: "Share sheet", subtitle: "Share text to a Shortcut that opens this app's link.") {
                EmptyView()
            }
        }
        .cardStyle()
    }

    // MARK: - About

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("About", subtitle: "Version 1.0 (1)")

            Text("iPhone Organiser keeps tasks and inbox items in SwiftData on this iPhone. Tokens are in the Keychain. Nothing is sent anywhere except the connectors you connect, your Freebuff bridge and your own model host.")
                .font(Typeface.caption)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Palette.mint)
                Text("No analytics. No accounts of our own.")
                    .font(Typeface.caption)
                    .foregroundStyle(Palette.textTertiary)
            }
            .accessibilityElement(children: .combine)
        }
        .cardStyle()
    }
}
