//
//  GitHubConnector.swift
//  iPhone Organiser
//
//  Sign in with the OAuth device flow (RFC 8628): no client secret is needed on
//  the phone. The user sees a short code, opens github.com/login/device and
//  approves. Tokens are kept in the Keychain.
//

import Foundation

@MainActor
final class GitHubConnector: ConnectorProviding {

    let id = ConnectorID.github
    private let tokenKey = "github.token"
    private let loginKey = "github.login"

    /// The manager uses this to show the code on screen while waiting.
    var deviceCodeHandler: (@MainActor (_ userCode: String, _ verificationURL: URL) -> Void)?

    /// A saved personal access token works with no app registration.
    var hasToken: Bool { KeychainStore.read(tokenKey) != nil }

    var isConfigured: Bool { AppConfig.GitHub.isConfigured || hasToken }

    var configurationHint: String? {
        if hasToken { return nil }
        if AppConfig.GitHub.isConfigured { return nil }
        return "Sign in with a personal access token, or add an OAuth client ID in Config/AppConfig.swift."
    }

    // MARK: - Connection

    func connect() async throws -> String? {
        if let token = KeychainStore.read(tokenKey) {
            return try await fetchLogin(token: token)
        }
        guard AppConfig.GitHub.isConfigured else {
            throw ConnectorError.notConfigured("Paste a GitHub personal access token below, then tap Connect.")
        }

        let device = try await requestDeviceCode()
        if let url = URL(string: device.verification_uri) {
            deviceCodeHandler?(device.user_code, url)
        }

        var interval = max(device.interval, 5)
        let deadline = Date().addingTimeInterval(Double(device.expires_in))

        while Date() < deadline {
            try await Task.sleep(nanoseconds: UInt64(interval) * 1_000_000_000)
            do {
                if let token = try await pollForToken(deviceCode: device.device_code) {
                    KeychainStore.save(token, for: tokenKey)
                    let login = try await fetchLogin(token: token)
                    KeychainStore.save(login, for: loginKey)
                    return login
                }
            } catch GitHubFlowError.slowDown {
                interval += 5
            } catch GitHubFlowError.pending {
                continue
            }
        }
        throw ConnectorError.failed("The GitHub code expired. Try again.")
    }

    /// Sign in with a personal access token from github.com/settings/tokens.
    /// The token is checked with one API call, then kept in the Keychain.
    func signIn(token raw: String) async throws -> String {
        let token = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            throw ConnectorError.notConfigured("Paste a GitHub personal access token first.")
        }
        let login = try await fetchLogin(token: token)
        KeychainStore.save(token, for: tokenKey)
        KeychainStore.save(login, for: loginKey)
        return login
    }

    func disconnect() async {
        KeychainStore.delete(tokenKey)
        KeychainStore.delete(loginKey)
    }

    // MARK: - Device flow

    private struct DeviceCode: Decodable {
        let device_code: String
        let user_code: String
        let verification_uri: String
        let expires_in: Int
        let interval: Int
    }

    private struct TokenAnswer: Decodable {
        let access_token: String?
        let error: String?
        let error_description: String?
    }

    private enum GitHubFlowError: Error {
        case pending
        case slowDown
    }

    private func requestDeviceCode() async throws -> DeviceCode {
        guard let url = URL(string: AppConfig.GitHub.deviceCodeURL) else { throw HTTPError.badURL }
        let body = formEncode([
            "client_id": AppConfig.GitHub.clientID,
            "scope": AppConfig.GitHub.scopes
        ])
        let (data, response) = try await HTTPClient.request(url,
                                                            method: "POST",
                                                            headers: [
                                                                "Accept": "application/json",
                                                                "Content-Type": "application/x-www-form-urlencoded"
                                                            ],
                                                            body: body)
        guard (200..<300).contains(response.statusCode) else {
            throw HTTPError.status(response.statusCode, "GitHub did not start the sign-in.")
        }
        do {
            return try JSONDecoder().decode(DeviceCode.self, from: data)
        } catch {
            throw ConnectorError.failed("GitHub did not return a device code. Check the client ID.")
        }
    }

    private func pollForToken(deviceCode: String) async throws -> String? {
        guard let url = URL(string: AppConfig.GitHub.tokenURL) else { throw HTTPError.badURL }
        let body = formEncode([
            "client_id": AppConfig.GitHub.clientID,
            "device_code": deviceCode,
            "grant_type": "urn:ietf:params:oauth:grant-type:device_code"
        ])
        let (data, response) = try await HTTPClient.request(url,
                                                            method: "POST",
                                                            headers: [
                                                                "Accept": "application/json",
                                                                "Content-Type": "application/x-www-form-urlencoded"
                                                            ],
                                                            body: body)
        guard (200..<300).contains(response.statusCode) else {
            throw HTTPError.status(response.statusCode, "GitHub refused the token request.")
        }
        guard let answer = try? JSONDecoder().decode(TokenAnswer.self, from: data) else {
            throw ConnectorError.failed("GitHub's answer could not be read.")
        }
        if let token = answer.access_token, !token.isEmpty {
            return token
        }
        switch answer.error {
        case "authorization_pending": throw GitHubFlowError.pending
        case "slow_down": throw GitHubFlowError.slowDown
        case "expired_token": throw ConnectorError.failed("The code expired. Try again.")
        case "access_denied": throw ConnectorError.denied
        default:
            throw ConnectorError.failed(answer.error_description ?? "Sign in did not finish.")
        }
    }

    private func formEncode(_ values: [String: String]) -> Data {
        var components = URLComponents()
        components.queryItems = values.map { URLQueryItem(name: $0.key, value: $0.value) }
        return (components.percentEncodedQuery ?? "").data(using: .utf8) ?? Data()
    }

    // MARK: - Reading

    private func token() throws -> String {
        guard let token = KeychainStore.read(tokenKey) else {
            throw ConnectorError.failed("Sign in with GitHub first.")
        }
        return token
    }

    private func fetchLogin(token: String) async throws -> String {
        struct User: Decodable {
            let login: String?
            let name: String?
        }
        guard let url = URL(string: "\(AppConfig.GitHub.apiBase)/user") else { throw HTTPError.badURL }
        let user = try await HTTPClient.getJSON(User.self, url: url, headers: headers(token))
        return user.login ?? user.name ?? "GitHub"
    }

    func fetchItems() async throws -> [ConnectorPayload] {
        let token = try token()
        var payloads: [ConnectorPayload] = []
        var errors: [String] = []

        do {
            payloads.append(contentsOf: try await fetchAssignedWork(token: token))
        } catch {
            errors.append("Issues: \(error.localizedDescription)")
        }
        do {
            payloads.append(contentsOf: try await fetchNotifications(token: token))
        } catch {
            errors.append("Notifications: \(error.localizedDescription)")
        }
        if payloads.isEmpty && !errors.isEmpty {
            throw ConnectorError.failed(errors.joined(separator: "\n"))
        }
        return payloads
    }

    private func headers(_ token: String) -> [String: String] {
        [
            "Authorization": "Bearer \(token)",
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28"
        ]
    }

    private func fetchAssignedWork(token: String) async throws -> [ConnectorPayload] {
        struct Label: Decodable {
            let name: String?
        }
        struct Repository: Decodable {
            let full_name: String?
        }
        struct Issue: Decodable {
            struct PullRequestMarker: Decodable {
                let url: String?
            }
            let number: Int
            let title: String
            let body: String?
            let html_url: String?
            let updated_at: String?
            let labels: [Label]?
            let repository: Repository?
            let pull_request: PullRequestMarker?
        }

        guard var components = URLComponents(string: "\(AppConfig.GitHub.apiBase)/issues") else {
            throw HTTPError.badURL
        }
        components.queryItems = [
            URLQueryItem(name: "filter", value: "assigned"),
            URLQueryItem(name: "state", value: "open"),
            URLQueryItem(name: "per_page", value: "20")
        ]
        guard let url = components.url else { throw HTTPError.badURL }

        let issues = try await HTTPClient.getJSON([Issue].self, url: url, headers: headers(token))
        return issues.map { issue in
            let isPR = issue.pull_request != nil
            let repoName = issue.repository?.full_name ?? "GitHub"
            let labelText = (issue.labels ?? []).compactMap { $0.name }.prefix(3).joined(separator: ", ")
            return ConnectorPayload(title: issue.title,
                                    summary: "\(repoName) · #\(issue.number)" + (labelText.isEmpty ? "" : " · \(labelText)"),
                                    body: issue.body ?? "",
                                    source: .github,
                                    kind: isPR ? .pullRequest : .issue,
                                    receivedAt: GraphDate.parse(issue.updated_at) ?? Date(),
                                    author: repoName,
                                    linkURL: issue.html_url)
        }
    }

    private func fetchNotifications(token: String) async throws -> [ConnectorPayload] {
        struct Subject: Decodable {
            let title: String?
            let type: String?
            let url: String?
        }
        struct Repository: Decodable {
            let full_name: String?
        }
        struct Notification: Decodable {
            let id: String
            let subject: Subject?
            let repository: Repository?
            let updated_at: String?
        }

        guard let url = URL(string: "\(AppConfig.GitHub.apiBase)/notifications?all=false&per_page=15") else {
            throw HTTPError.badURL
        }
        let notifications = try await HTTPClient.getJSON([Notification].self, url: url, headers: headers(token))
        return notifications.compactMap { notification in
            guard let subject = notification.subject, let title = subject.title else { return nil }
            let kind: InboxKind
            switch subject.type {
            case "PullRequest": kind = .pullRequest
            case "Issue": kind = .issue
            default: kind = .notification
            }
            return ConnectorPayload(title: title,
                                    summary: "\(notification.repository?.full_name ?? "GitHub") · notification",
                                    body: subject.type ?? "",
                                    source: .github,
                                    kind: kind,
                                    receivedAt: GraphDate.parse(notification.updated_at) ?? Date(),
                                    author: "GitHub",
                                    linkURL: subject.url.map { "https://github.com/\($0)" })
        }
    }
}
