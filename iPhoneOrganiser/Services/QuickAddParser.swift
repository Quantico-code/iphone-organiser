//
//  QuickAddParser.swift
//  iPhone Organiser
//
//  Turns a URL or a line of text into a task.
//  URL:      iphoneorganiser://add?title=Essay&due=tomorrow&notes=Intro&project=English&tags=essay,urgent&priority=high
//  Text:     "Essay plan #English @essay tomorrow !!"
//

import Foundation

struct QuickAddRequest: Equatable {
    var title: String
    var notes: String = ""
    var dueDate: Date?
    var projectName: String?
    var tags: [String] = []
    var priority: Priority = .none
    var source: String = "manual"
    var linkURL: String?

    var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

enum QuickAddParser {

    static func parse(url: URL, now: Date = Date()) -> QuickAddRequest? {
        guard let scheme = url.scheme?.lowercased(), scheme == AppConfig.urlScheme else { return nil }
        let host = (url.host ?? "").lowercased()
        let path = url.path.lowercased()
        let isAdd = host == "add" || path.contains("add")
        guard isAdd else { return nil }

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []
        func value(_ name: String) -> String? {
            items.first { $0.name.lowercased() == name }?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .nilIfEmpty
        }

        guard let title = value("title") else { return nil }
        var request = QuickAddRequest(title: title.replacingOccurrences(of: "+", with: " "))
        request.notes = value("notes") ?? value("body") ?? ""
        request.projectName = value("project")
        request.linkURL = value("url")
        if let tags = value("tags") {
            request.tags = tags
                .split(whereSeparator: { $0 == "," || $0 == " " })
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
        if let priority = value("priority") {
            request.priority = parsePriority(priority)
        }
        if let due = value("due") {
            request.dueDate = parseDue(due, now: now)
        }
        request.source = value("source") ?? "manual"
        return request.isValid ? request : nil
    }

    /// Reads one line of text, e.g. from the clipboard or the share sheet.
    static func parse(text: String, now: Date = Date()) -> QuickAddRequest? {
        var working = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !working.isEmpty else { return nil }

        var request = QuickAddRequest(title: "")

        // Very long text: keep a readable title, move the rest to notes.
        if working.count > 140 {
            let firstLine = working.split(separator: "\n").first.map(String.init) ?? working
            request.title = String(firstLine.prefix(120))
            request.notes = working
            working = request.title
        } else {
            request.title = working
        }

        // #project
        if let hash = working.split(separator: " ").first(where: { $0.hasPrefix("#") && $0.count > 1 }) {
            request.projectName = String(hash.dropFirst())
            request.title = request.title.replacingOccurrences(of: String(hash), with: "")
        }

        // @tags
        let tags = working.split(separator: " ")
            .filter { $0.hasPrefix("@") && $0.count > 1 }
            .map { String($0.dropFirst()) }
        if !tags.isEmpty {
            request.tags = tags
            for tag in tags {
                request.title = request.title.replacingOccurrences(of: "@\(tag)", with: "")
            }
        }

        // !!! high, !! medium, ! low
        if let mark = working.split(separator: " ").first(where: { $0.allSatisfy { $0 == "!" } && !$0.isEmpty }) {
            request.priority = parsePriority(String(mark))
            request.title = request.title.replacingOccurrences(of: String(mark), with: "")
        }

        // " by tomorrow" / " due 2026-01-14"
        let lowered = working.lowercased()
        for marker in [" by ", " due "] {
            if let range = lowered.range(of: marker, options: .backwards) {
                let candidate = String(working[range.upperBound...])
                if let date = parseDue(candidate, now: now) {
                    request.dueDate = date
                    request.title = String(working[..<range.lowerBound])
                }
                break
            }
        }

        request.title = request.title
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return request.isValid ? request : nil
    }

    static func parsePriority(_ text: String) -> Priority {
        switch text.lowercased() {
        case "high", "h", "!!!", "1": return .high
        case "medium", "med", "m", "!!", "2": return .medium
        case "low", "l", "!", "3": return .low
        default: return .none
        }
    }

    static func parseDue(_ text: String, now: Date = Date()) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: trimmed) { return date }

        // "tomorrow 17:30" or "today 09:00"
        let parts = trimmed.lowercased().split(separator: " ").map(String.init)
        if parts.count == 2, let day = DateText.parseDate(parts[0], now: now),
           let time = DateText.parseDate(parts[1], now: now) {
            let comps = DateText.calendar.dateComponents([.hour, .minute], from: time)
            return DateText.calendar.date(bySettingHour: comps.hour ?? 9,
                                          minute: comps.minute ?? 0,
                                          second: 0,
                                          of: day)
        }

        return DateText.parseDate(trimmed, now: now)
    }
}

extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
