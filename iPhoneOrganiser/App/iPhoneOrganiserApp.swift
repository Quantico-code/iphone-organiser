//
//  iPhoneOrganiserApp.swift
//  iPhone Organiser
//

import SwiftUI
import SwiftData

@main
struct iPhoneOrganiserApp: App {

    private let container: ModelContainer

    @StateObject private var theme = ThemeStore()
    @StateObject private var router = AppRouter()
    @StateObject private var connectors = ConnectorManager()
    @StateObject private var bridge = FreebuffBridge()
    @StateObject private var assistant = AssistantService()

    init() {
        container = iPhoneOrganiserApp.makeContainer()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(theme)
                .environmentObject(router)
                .environmentObject(connectors)
                .environmentObject(bridge)
                .environmentObject(assistant)
                .preferredColorScheme(theme.appearance.colorScheme)
                .tint(Palette.accent)
        }
        .modelContainer(container)
    }

    private static func makeContainer() -> ModelContainer {
        let schema = Schema([
            TaskItem.self,
            ProjectItem.self,
            InboxItem.self,
            ConnectorAccount.self
        ])

        do {
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            // A corrupt or old store: fall back to memory so the app still runs.
            let memoryConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                return try ModelContainer(for: schema, configurations: [memoryConfiguration])
            } catch {
                fatalError("The local store could not be opened: \(error)")
            }
        }
    }
}
