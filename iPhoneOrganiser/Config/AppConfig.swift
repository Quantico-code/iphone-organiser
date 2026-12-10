//
//  AppConfig.swift
//  iPhone Organiser
//
//  The single place for every third-party identifier.
//  Replace the PASTE_… values below with the IDs from your own app registrations.
//  See README.md → "App registrations you must create".
//

import Foundation

enum AppConfig {

    // MARK: - App identity

    static let urlScheme = "iphoneorganiser"
    static let displayName = "iPhone Organiser"

    // Must match the bundle identifier of the app target. MSAL and the OAuth
    // redirect URI both depend on it.
    static let bundleIdentifier = "com.lucasowen.iphoneorganiser"

    static let placeholderPrefix = "PASTE_"

    static func isPlaceholder(_ value: String) -> Bool {
        value.isEmpty || value.hasPrefix(placeholderPrefix)
    }

    // MARK: - Microsoft 365 (Outlook mail, Calendar, Teams)

    enum Microsoft {

        /// Application (client) ID from your Entra ID app registration.
        /// You can also paste it in the app: Connections → Microsoft 365.
        static let clientID = "PASTE_MICROSOFT_CLIENT_ID_HERE"

        /// Where the in-app value is kept.
        static let clientIDKey = "microsoft.clientID"

        /// The client ID typed into the app, if there is one.
        static var clientIDOverride: String? {
            let stored = UserDefaults.standard.string(forKey: clientIDKey) ?? ""
            let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        static var effectiveClientID: String {
            clientIDOverride ?? clientID
        }

        /// "common" lets both school accounts and personal accounts sign in.
        /// Use your school tenant ID to lock it to one organisation.
        static let tenant = "common"

        /// Must be listed as a "Mobile and desktop application" redirect URI
        /// in the app registration. MSAL builds this from the bundle ID.
        static let redirectURI = "msauth.\(AppConfig.bundleIdentifier)://auth"

        /// Delegated permissions, asked for at sign-in.
        static let scopes: [String] = [
            "https://graph.microsoft.com/User.Read",
            "https://graph.microsoft.com/Mail.Read",
            "https://graph.microsoft.com/Calendars.Read",
            "https://graph.microsoft.com/Chat.Read"
        ]

        static let graphBase = "https://graph.microsoft.com/v1.0"
        static let authorizeBase = "https://login.microsoftonline.com/\(tenant)/oauth2/v2.0/authorize"
        static let tokenBase = "https://login.microsoftonline.com/\(tenant)/oauth2/v2.0/token"

        static var isConfigured: Bool { !AppConfig.isPlaceholder(effectiveClientID) }
    }

    // MARK: - GitHub

    enum GitHub {

        /// Client ID of a GitHub OAuth app. The device flow needs no secret.
        static let clientID = "PASTE_GITHUB_CLIENT_ID_HERE"

        static let scopes = "read:user repo notifications"
        static let apiBase = "https://api.github.com"
        static let deviceCodeURL = "https://github.com/login/device/code"
        static let tokenURL = "https://github.com/login/oauth/access_token"
        static let verificationURL = "https://github.com/login/device"

        static var isConfigured: Bool { !AppConfig.isPlaceholder(clientID) }
    }

    // MARK: - Freebuff bridge (local server on the Mac)

    enum Bridge {
        /// Change this in Settings → Freebuff, or paste your Mac's address.
        static let defaultBaseURL = "http://Lucass-MacBook-Air.local:7317"
        static let healthPath = "/health"
        static let itemsPath = "/items"

        /// Names the app tries when you tap "Find my Mac".
        static let candidates = [
            "http://Lucass-MacBook-Air.local:7317",
            "http://lucas-mac.local:7317",
            "http://macbook-air.local:7317"
        ]
    }

    // MARK: - Assistant model (Ollama on the Mac, over the LAN)

    enum Model {
        static let defaultBaseURL = "http://lucas-mac.local:11434"
        static let defaultModelName = "llama3.2"
    }

    // MARK: - Local storage

    enum Storage {
        static let bridgeURLKey = "freebuff.bridge.baseURL"
        static let modelHostKey = "assistant.model.baseURL"
        static let modelNameKey = "assistant.model.name"
        static let appearanceKey = "ui.appearance"
        static let styleKey = "ui.style"
        static let lastClipboardKey = "intake.lastClipboard"
        static let didSeedKey = "data.didSeed.v1"
        static let keychainService = "com.lucasowen.iphoneorganiser.tokens"
    }
}
