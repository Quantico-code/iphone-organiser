//
//  HTTPClient.swift
//  iPhone Organiser
//

import Foundation

enum HTTPError: LocalizedError {
    case badURL
    case status(Int, String)
    case decoding(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "That address is not a valid URL."
        case .status(let code, let message):
            return "The server answered \(code). \(message)"
        case .decoding(let detail):
            return "The answer could not be read. \(detail)"
        case .transport(let detail):
            return detail
        }
    }

    /// A short line the UI can show without leaking JSON.
    var friendlyMessage: String {
        switch self {
        case .badURL:
            return "Check the address in Settings."
        case .status(let code, _):
            if code == 401 || code == 403 { return "Sign in again in Connectors." }
            if code == 404 { return "Nothing was found at that address." }
            return "The server answered \(code)."
        case .decoding:
            return "The reply had an unexpected format."
        case .transport:
            return "The server could not be reached."
        }
    }
}

struct HTTPClient {

    static func request(_ url: URL,
                        method: String = "GET",
                        headers: [String: String] = [:],
                        body: Data? = nil,
                        timeout: TimeInterval = 20) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        if let body = body {
            request.httpBody = body
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw HTTPError.transport("No answer from the server.")
            }
            return (data, http)
        } catch let error as HTTPError {
            throw error
        } catch {
            throw HTTPError.transport(error.localizedDescription)
        }
    }

    static func getJSON<T: Decodable>(_ type: T.Type,
                                      url: URL,
                                      headers: [String: String] = [:],
                                      timeout: TimeInterval = 20) async throws -> T {
        let (data, response) = try await request(url, headers: headers, timeout: timeout)
        guard (200..<300).contains(response.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw HTTPError.status(response.statusCode, String(text.prefix(200)))
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw HTTPError.decoding(error.localizedDescription)
        }
    }

    static func postJSON<T: Decodable>(_ type: T.Type,
                                       url: URL,
                                       headers: [String: String] = [:],
                                       body: Encodable,
                                       timeout: TimeInterval = 20) async throws -> T {
        let encoder = JSONEncoder()
        let data = try encoder.encode(AnyEncodable(body))
        var allHeaders = headers
        allHeaders["Content-Type"] = "application/json"
        let (responseData, response) = try await request(url, method: "POST", headers: allHeaders, body: data, timeout: timeout)
        guard (200..<300).contains(response.statusCode) else {
            let text = String(data: responseData, encoding: .utf8) ?? ""
            throw HTTPError.status(response.statusCode, String(text.prefix(200)))
        }
        do {
            return try JSONDecoder().decode(T.self, from: responseData)
        } catch {
            throw HTTPError.decoding(error.localizedDescription)
        }
    }
}

/// Allows any Encodable value to be passed to postJSON.
struct AnyEncodable: Encodable {
    private let encodeClosure: (Encoder) throws -> Void

    init(_ value: Encodable) {
        encodeClosure = { encoder in try value.encode(to: encoder) }
    }

    func encode(to encoder: Encoder) throws {
        try encodeClosure(encoder)
    }
}
