//
//  AssistantService.swift
//  iPhone Organiser
//
//  Ask: questions about the user's own data.
//  The model runs on the user's Mac (Ollama over the LAN). When it cannot be
//  reached the app says so clearly and still answers from offline rules.
//

import Foundation

struct ChatMessage: Identifiable, Equatable {
    enum Role: String {
        case user
        case assistant
        case system
    }

    let id: UUID
    let role: Role
    let text: String
    var isError: Bool

    init(role: Role, text: String, isError: Bool = false) {
        self.id = UUID()
        self.role = role
        self.text = text
        self.isError = isError
    }
}

@MainActor
final class AssistantService: ObservableObject {

    enum Connection: Equatable {
        case unchecked
        case checking
        case ready(model: String, available: [String])
        case offline(reason: String)

        var isReady: Bool {
            if case .ready = self { return true }
            return false
        }

        var label: String {
            switch self {
            case .unchecked: return "Not checked"
            case .checking: return "Checking your Mac…"
            case .ready(let model, _): return "Model ready · \(model)"
            case .offline: return "Model not reachable"
            }
        }
    }

    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var isThinking = false
    @Published private(set) var connection: Connection = .unchecked
    @Published private(set) var lastError: String?

    @Published var hostString: String {
        didSet { UserDefaults.standard.set(hostString, forKey: AppConfig.Storage.modelHostKey) }
    }

    @Published var modelName: String {
        didSet { UserDefaults.standard.set(modelName, forKey: AppConfig.Storage.modelNameKey) }
    }

    init() {
        hostString = UserDefaults.standard.string(forKey: AppConfig.Storage.modelHostKey)
            ?? AppConfig.Model.defaultBaseURL
        modelName = UserDefaults.standard.string(forKey: AppConfig.Storage.modelNameKey)
            ?? AppConfig.Model.defaultModelName
        messages = [
            ChatMessage(role: .assistant,
                        text: "Ask me about your week, your inbox, or what to do next. I answer from your own data on this iPhone.")
        ]
    }

    var hostURL: URL? {
        let trimmed = hostString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
    }

    // MARK: - Connection

    func checkConnection() async {
        guard let host = hostURL else {
            connection = .offline(reason: "Add your Mac's address first.")
            return
        }
        connection = .checking
        do {
            let url = host.appendingPathComponent("api/tags")
            let tags = try await HTTPClient.getJSON(OllamaTags.self, url: url, timeout: 4)
            let names = tags.models.map { $0.name }
            let chosen = names.first { $0 == modelName } ?? names.first { $0.hasPrefix(modelName) } ?? modelName
            connection = .ready(model: chosen, available: names)
            lastError = nil
        } catch let error as HTTPError {
            connection = .offline(reason: error.friendlyMessage)
            lastError = error.friendlyMessage
        } catch {
            connection = .offline(reason: "The model host could not be reached.")
            lastError = "The model host could not be reached."
        }
    }

    // MARK: - Chat

    func send(_ text: String, briefing: Briefing) async {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }

        messages.append(ChatMessage(role: .user, text: question))
        isThinking = true
        defer { isThinking = false }

        if connection.isReady == false {
            await checkConnection()
        }

        if case .ready = connection, let answer = await askModel(question: question, briefing: briefing) {
            messages.append(ChatMessage(role: .assistant, text: answer))
            lastError = nil
            Haptics.play(.soft)
            return
        }

        // Offline fallback: clear message, then a rule-based answer.
        let reason = offlineReason()
        let fallback = OfflineAnswers.answer(to: question, briefing: briefing)
        let prefix = "Your Mac's model is not reachable (\(reason)). Here is an offline answer:\n\n"
        messages.append(ChatMessage(role: .assistant, text: prefix + fallback, isError: false))
        Haptics.play(.warning)
    }

    // MARK: - Focus refinement

    /// Asks the model for a better one-line "why" for the focus card.
    /// Returns nil when the model is not reachable, so the rules keep control.
    func refineFocus(_ plan: FocusPlan, briefing: Briefing) async -> FocusPlan? {
        if !connection.isReady {
            await checkConnection()
        }
        guard connection.isReady else { return nil }

        let prompt = """
        Here is my organiser state.
        \(briefing.promptText)

        The app suggests: "\(plan.primary.headline)" because "\(plan.primary.reason)".
        Rewrite that reason as one short sentence of no more than 22 words, telling me why this is the right next thing.
        Answer with the sentence only. British English. No quotes.
        """

        guard let text = await oneShot(prompt), !text.isEmpty else { return nil }
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        guard cleaned.split(separator: " ").count <= 40 else { return nil }

        let primary = FocusRecommendation(kind: plan.primary.kind,
                                          headline: plan.primary.headline,
                                          reason: cleaned,
                                          detailLines: plan.primary.detailLines,
                                          taskID: plan.primary.taskID,
                                          score: plan.primary.score,
                                          estimatedMinutes: plan.primary.estimatedMinutes)
        return FocusPlan(primary: primary,
                         next: plan.next,
                         generatedAt: plan.generatedAt,
                         confidence: .refined)
    }

    private func oneShot(_ prompt: String) async -> String? {
        guard let host = hostURL else { return nil }
        let url = host.appendingPathComponent("api/chat")
        let payload = OllamaChatRequest(model: modelName,
                                        messages: [OllamaMessage(role: "user", content: prompt)],
                                        stream: false,
                                        options: OllamaOptions(temperature: 0.4, num_predict: 120))
        do {
            let response = try await HTTPClient.postJSON(OllamaChatResponse.self,
                                                         url: url,
                                                         body: payload,
                                                         timeout: 40)
            return response.message?.content
        } catch {
            return nil
        }
    }

    private func offlineReason() -> String {
        if case .offline(let reason) = connection { return reason }
        return "no connection"
    }

    private func askModel(question: String, briefing: Briefing) async -> String? {
        guard let host = hostURL else { return nil }
        let url = host.appendingPathComponent("api/chat")

        let system = """
        You are the assistant inside iPhone Organiser, a personal organiser app.
        Answer only from the briefing below. Be brief and concrete. Use British English.
        If something is not in the briefing, say you do not have that data.

        BRIEFING
        \(briefing.promptText)
        """

        var history = messages
            .filter { $0.role != .system }
            .suffix(8)
            .map { OllamaMessage(role: $0.role.rawValue, content: $0.text) }
        history.insert(OllamaMessage(role: "system", content: system), at: 0)

        let payload = OllamaChatRequest(model: modelName,
                                        messages: history,
                                        stream: false,
                                        options: OllamaOptions(temperature: 0.3, num_predict: 400))

        do {
            let response = try await HTTPClient.postJSON(OllamaChatResponse.self,
                                                         url: url,
                                                         body: payload,
                                                         timeout: 60)
            if let content = response.message?.content, !content.isEmpty {
                return content.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if let error = response.error {
                connection = .offline(reason: error)
                return nil
            }
            return nil
        } catch let error as HTTPError {
            connection = .offline(reason: error.friendlyMessage)
            return nil
        } catch {
            connection = .offline(reason: "The model host could not be reached.")
            return nil
        }
    }

    func clear() {
        messages = [
            ChatMessage(role: .assistant,
                        text: "Ask me about your week, your inbox, or what to do next. I answer from your own data on this iPhone.")
        ]
    }
}

// MARK: - Ollama wire format

private struct OllamaMessage: Codable {
    let role: String
    let content: String
}

private struct OllamaOptions: Codable {
    let temperature: Double
    let num_predict: Int

    enum CodingKeys: String, CodingKey {
        case temperature
        case num_predict
    }
}

private struct OllamaChatRequest: Encodable {
    let model: String
    let messages: [OllamaMessage]
    let stream: Bool
    let options: OllamaOptions
}

private struct OllamaChatResponse: Decodable {
    struct Message: Decodable {
        let role: String?
        let content: String?
    }

    let message: Message?
    let error: String?
}

private struct OllamaTags: Decodable {
    struct Model: Decodable {
        let name: String
    }

    let models: [Model]
}

// MARK: - Offline answers

enum OfflineAnswers {

    static func answer(to question: String, briefing: Briefing) -> String {
        let text = question.lowercased()

        if text.contains("unread") || text.contains("inbox") || text.contains("mail") {
            return inboxSummary(briefing)
        }
        if text.contains("today") || text.contains("now") || text.contains("next") {
            return todaySummary(briefing)
        }
        if text.contains("week") || text.contains("due") || text.contains("deadline") {
            return weekSummary(briefing)
        }
        if text.contains("overdue") || text.contains("late") {
            return overdueSummary(briefing)
        }
        return generalSummary(briefing)
    }

    static func weekSummary(_ briefing: Briefing) -> String {
        let cal = DateText.calendar
        guard let week = cal.dateInterval(of: .weekOfYear, for: briefing.now) else {
            return generalSummary(briefing)
        }
        let dueThisWeek = briefing.tasks.filter { task in
            guard let due = task.dueDate else { return false }
            return due < week.end
        }
        guard !dueThisWeek.isEmpty else {
            return "Nothing is due this week. \(briefing.tasks.count) tasks are open, none with a date before Sunday."
        }
        var lines = ["Due by the end of this week:"]
        for task in dueThisWeek.prefix(8) {
            lines.append("• \(task.title) — \(task.dueLabel)")
        }
        if dueThisWeek.count > 8 {
            lines.append("…and \(dueThisWeek.count - 8) more.")
        }
        return lines.joined(separator: "\n")
    }

    static func inboxSummary(_ briefing: Briefing) -> String {
        guard !briefing.unread.isEmpty else {
            return "Your inbox is clear. \(briefing.inboxTotal) items are filed, none unread."
        }
        var counts: [String: Int] = [:]
        for item in briefing.unread {
            counts[item.source, default: 0] += 1
        }
        let breakdown = counts
            .sorted { $0.value > $1.value }
            .map { "\($0.key) \($0.value)" }
            .joined(separator: ", ")
        var lines = ["\(briefing.unread.count) unread: \(breakdown).", "Most worth your time:"]
        for item in briefing.unread.prefix(5) {
            lines.append("• \(item.title) — \(item.source)")
        }
        return lines.joined(separator: "\n")
    }

    static func todaySummary(_ briefing: Briefing) -> String {
        var lines: [String] = []
        if briefing.events.isEmpty {
            lines.append("No events today.")
        } else {
            lines.append("Today:")
            for event in briefing.events.prefix(6) {
                lines.append("• \(DateText.timeString(event.start)) \(event.title)")
            }
        }
        let overdue = briefing.tasks.filter { $0.isOverdue }
        if let first = overdue.first {
            lines.append("Overdue: \(first.title) (\(first.dueLabel)).")
        } else if let next = briefing.tasks.first(where: { $0.dueDate != nil }) {
            lines.append("Next deadline: \(next.title) — \(next.dueLabel).")
        } else if let any = briefing.tasks.first {
            lines.append("Nothing dated. You could start: \(any.title).")
        }
        return lines.joined(separator: "\n")
    }

    static func overdueSummary(_ briefing: Briefing) -> String {
        let overdue = briefing.tasks.filter { $0.isOverdue }
        guard !overdue.isEmpty else { return "Nothing is overdue. Good." }
        var lines = ["\(overdue.count) overdue:"]
        for task in overdue.prefix(8) {
            lines.append("• \(task.title) — \(task.dueLabel)")
        }
        return lines.joined(separator: "\n")
    }

    static func generalSummary(_ briefing: Briefing) -> String {
        "You have \(briefing.tasks.count) open tasks, \(briefing.unread.count) unread items and \(briefing.events.count) events today. Ask about your week, your inbox, or what is overdue."
    }
}
