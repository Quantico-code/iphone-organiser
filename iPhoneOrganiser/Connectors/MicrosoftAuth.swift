//
//  MicrosoftAuth.swift
//  iPhone Organiser
//
//  Microsoft identity platform sign-in.
//
//  Preferred path: MSAL (the Microsoft Authentication Library). Add it in Xcode
//  with File → Add Package Dependencies → https://github.com/AzureAD/microsoft-authentication-library-for-objc
//  and the code below uses it automatically.
//
//  If MSAL is not in the project the app still signs in properly, using the
//  OAuth 2.0 authorisation-code flow with PKCE through
//  ASWebAuthenticationSession. Both paths use the same redirect URI and scopes,
//  so the same app registration works for either.
//

import Foundation
import AuthenticationServices
import UIKit
import CryptoKit
import Security

#if canImport(MSAL)
import MSAL
#endif

// MARK: - Tokens for the built-in flow

struct MicrosoftTokens: Codable {
    var accessToken: String
    var refreshToken: String?
    var expiresAt: Date

    var isExpired: Bool {
        expiresAt.timeIntervalSinceNow < 120
    }
}

// MARK: - Presentation anchor

final class WebAuthAnchor: NSObject, ASWebAuthenticationPresentationContextProviding {

    static func presentingViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        let activeScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard let window = activeScene?.windows.first(where: { $0.isKeyWindow }) ?? activeScene?.windows.first else {
            return nil
        }
        var top = window.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        WebAuthAnchor.presentingViewController()?.view.window ?? ASPresentationAnchor()
    }
}

// MARK: - Auth

@MainActor
final class MicrosoftAuth {

    private let tokenKey = "microsoft.tokens"
    private let accountKey = "microsoft.account"
    private var session: ASWebAuthenticationSession?
    private var anchor: WebAuthAnchor?

    var hasAccount: Bool {
        #if canImport(MSAL)
        if msalAccount() != nil { return true }
        #endif
        return KeychainStore.read(tokenKey) != nil
    }

    // MARK: Sign in

    func signIn() async throws {
        #if canImport(MSAL)
        try await msalInteractiveSignIn()
        #else
        try await pkceSignIn()
        #endif
    }

    func signOut() async {
        #if canImport(MSAL)
        if let application = try? msalApplication() {
            if let accounts = try? application.allAccounts() {
                for account in accounts {
                    try? application.remove(account)
                }
            }
        }
        #endif
        KeychainStore.delete(tokenKey)
        KeychainStore.delete(accountKey)
    }

    // MARK: Access token

    func accessToken(forceRefresh: Bool = false) async throws -> String {
        #if canImport(MSAL)
        return try await msalSilentToken()
        #else
        guard var tokens = storedTokens() else {
            throw ConnectorError.failed("Sign in with Microsoft first.")
        }
        if tokens.isExpired || forceRefresh {
            tokens = try await refreshTokens(tokens)
        }
        return tokens.accessToken
        #endif
    }

    func currentAccount() -> String? {
        KeychainStore.read(accountKey)
    }

    func rememberAccount(_ label: String) {
        KeychainStore.save(label, for: accountKey)
    }

    // MARK: - MSAL path

    #if canImport(MSAL)

    private func msalApplication() throws -> MSALPublicClientApplication {
        guard AppConfig.Microsoft.isConfigured else {
            throw ConnectorError.notConfigured("Add your Microsoft client ID in Config/AppConfig.swift.")
        }
        let config = try MSALPublicClientApplicationConfig(clientId: AppConfig.Microsoft.effectiveClientID,
                                                          redirectUri: AppConfig.Microsoft.redirectURI,
                                                          authority: nil)
        return try MSALPublicClientApplication(configuration: config)
    }

    private func msalAccount() -> MSALAccount? {
        guard let application = try? msalApplication() else { return nil }
        guard let accounts = try? application.allAccounts() else { return nil }
        return accounts.first
    }

    private func msalInteractiveSignIn() async throws {
        let application = try msalApplication()
        guard let presenter = WebAuthAnchor.presentingViewController() else {
            throw ConnectorError.failed("No window to show the sign-in page.")
        }
        let webViewParameters = MSALWebviewParameters(authPresentationViewController: presenter)
        let parameters = MSALInteractiveTokenParameters(scopes: AppConfig.Microsoft.scopes,
                                                        webviewParameters: webViewParameters)

        let result: MSALResult = try await withCheckedThrowingContinuation { continuation in
            application.acquireToken(with: parameters) { result, error in
                if let result = result {
                    continuation.resume(returning: result)
                } else {
                    continuation.resume(throwing: ConnectorError.failed(error?.localizedDescription ?? "Sign in failed."))
                }
            }
        }

        if let username = result.account?.username {
            rememberAccount(username)
        }
    }

    private func msalSilentToken() async throws -> String {
        let application = try msalApplication()
        guard let account = msalAccount() else {
            throw ConnectorError.failed("Sign in with Microsoft first.")
        }
        let parameters = MSALSilentTokenParameters(scopes: AppConfig.Microsoft.scopes, account: account)
        let result: MSALResult = try await withCheckedThrowingContinuation { continuation in
            application.acquireTokenSilent(with: parameters) { result, error in
                if let result = result {
                    continuation.resume(returning: result)
                } else {
                    continuation.resume(throwing: ConnectorError.failed(error?.localizedDescription ?? "The token could not be renewed."))
                }
            }
        }
        return result.accessToken
    }

    #else

    // MARK: - Built-in OAuth 2.0 + PKCE path

    private func pkceSignIn() async throws {
        guard AppConfig.Microsoft.isConfigured else {
            throw ConnectorError.notConfigured("Add your Microsoft client ID in Config/AppConfig.swift.")
        }

        let verifier = Self.randomVerifier()
        let challenge = Self.codeChallenge(for: verifier)
        let state = UUID().uuidString

        var components = URLComponents(string: AppConfig.Microsoft.authorizeBase)
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: AppConfig.Microsoft.effectiveClientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: AppConfig.Microsoft.redirectURI),
            URLQueryItem(name: "response_mode", value: "query"),
            URLQueryItem(name: "scope", value: AppConfig.Microsoft.scopes.joined(separator: " ") + " offline_access openid profile"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "prompt", value: "select_account")
        ]

        guard let authURL = components?.url else {
            throw ConnectorError.failed("The sign-in address could not be built.")
        }

        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: authURL,
                                                     callbackURLScheme: AppConfig.Microsoft.redirectURI.components(separatedBy: ":").first) { url, error in
                if let url = url {
                    continuation.resume(returning: url)
                } else if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                    continuation.resume(throwing: ConnectorError.cancelled)
                } else {
                    continuation.resume(throwing: ConnectorError.failed(error?.localizedDescription ?? "Sign in failed."))
                }
            }
            let anchor = WebAuthAnchor()
            session.presentationContextProvider = anchor
            session.prefersEphemeralWebBrowserSession = false
            self.anchor = anchor
            self.session = session
            if !session.start() {
                continuation.resume(throwing: ConnectorError.failed("The sign-in page could not open."))
            }
        }

        guard let components = URLComponents(url: callback, resolvingAgainstBaseURL: false) else {
            throw ConnectorError.failed("The sign-in answer could not be read.")
        }
        let items = components.queryItems ?? []
        if let error = items.first(where: { $0.name == "error" })?.value {
            let description = items.first(where: { $0.name == "error_description" })?.value ?? error
            throw ConnectorError.failed(description)
        }
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else {
            throw ConnectorError.failed("The sign-in answer was incomplete.")
        }

        let tokens = try await exchangeCode(code, verifier: verifier)
        save(tokens)
    }

    private func exchangeCode(_ code: String, verifier: String) async throws -> MicrosoftTokens {
        guard let url = URL(string: AppConfig.Microsoft.tokenBase) else {
            throw HTTPError.badURL
        }
        var components = URLComponents()
        let body = [
            "client_id": AppConfig.Microsoft.effectiveClientID,
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": AppConfig.Microsoft.redirectURI,
            "code_verifier": verifier,
            "scope": AppConfig.Microsoft.scopes.joined(separator: " ") + " offline_access openid profile"
        ]
        return try await postToken(body: body, url: url)
    }

    private func refreshTokens(_ tokens: MicrosoftTokens) async throws -> MicrosoftTokens {
        guard let refresh = tokens.refreshToken, let url = URL(string: AppConfig.Microsoft.tokenBase) else {
            throw ConnectorError.failed("Sign in with Microsoft again.")
        }
        let body = [
            "client_id": AppConfig.Microsoft.effectiveClientID,
            "grant_type": "refresh_token",
            "refresh_token": refresh,
            "redirect_uri": AppConfig.Microsoft.redirectURI,
            "scope": AppConfig.Microsoft.scopes.joined(separator: " ") + " offline_access openid profile"
        ]
        let refreshed = try await postToken(body: body, url: url)
        return refreshed
    }

    private func postToken(body: [String: String], url: URL) async throws -> MicrosoftTokens {
        var components = URLComponents()
        components.queryItems = body.map { URLQueryItem(name: $0.key, value: $0.value) }
        let encoded = (components.percentEncodedQuery ?? "").data(using: .utf8) ?? Data()

        let (data, response) = try await HTTPClient.request(url,
                                                            method: "POST",
                                                            headers: ["Content-Type": "application/x-www-form-urlencoded"],
                                                            body: encoded)
        guard (200..<300).contains(response.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw HTTPError.status(response.statusCode, String(text.prefix(200)))
        }

        struct TokenResponse: Decodable {
            let access_token: String
            let refresh_token: String?
            let expires_in: Int?
        }

        guard let decoded = try? JSONDecoder().decode(TokenResponse.self, from: data) else {
            throw HTTPError.decoding("The token answer had an unexpected shape.")
        }
        let tokens = MicrosoftTokens(accessToken: decoded.access_token,
                                     refreshToken: decoded.refresh_token,
                                     expiresAt: Date().addingTimeInterval(Double(decoded.expires_in ?? 3600)))
        save(tokens)
        return tokens
    }

    private func storedTokens() -> MicrosoftTokens? {
        guard let raw = KeychainStore.read(tokenKey),
              let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(MicrosoftTokens.self, from: data)
    }

    private func save(_ tokens: MicrosoftTokens) {
        guard let data = try? JSONEncoder().encode(tokens),
              let raw = String(data: data, encoding: .utf8) else { return }
        KeychainStore.save(raw, for: tokenKey)
    }

    // MARK: PKCE helpers

    static func randomVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncodedString()
    }

    static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64URLEncodedString()
    }

    #endif
}

extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
