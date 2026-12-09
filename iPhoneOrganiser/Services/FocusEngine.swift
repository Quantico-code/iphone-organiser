//
//  FocusEngine.swift
//  iPhone Organiser
//
//  The "what needs me now" rules. Pure functions, no network, no database.
//  A connected model can rewrite the wording later (see FocusRefiner), but the
//  decision itself is always available offline.
//

import Foundation

enum FocusEngine {

    /// How far ahead the rules look when nothing is due today.
    static let horizonDays = 7
    static let minimumGapMinutes = 20

    // MARK: - Entry point

    static func plan(for context: FocusContext) -> FocusPlan {
        let open = context.candidates.filter { !$0.isCompleted }
        let scored = open
            .map { candidate -> (candidate: FocusCandidate, score: Int) in
                (candidate, score(candidate, in: context))
            }
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                if lhs.candidate.dueDate != rhs.candidate.dueDate {
                    let left = lhs.candidate.dueDate ?? .distantFuture
                    let right = rhs.candidate.dueDate ?? .distantFuture
                    return left < right
                }
                if lhs.candidate.priority != rhs.candidate.priority {
                    return lhs.candidate.priority > rhs.candidate.priority
                }
                return lhs.candidate.title.localizedCaseInsensitiveCompare(rhs.candidate.title) == .orderedAscending
            }

        // 1. Nothing at all to do.
        if scored.isEmpty {
            return emptyPlan(for: context)
        }

        let top = scored[0]
        let gap = nextFreeGap(in: context)
        let isUrgent = score(top.candidate, in: context) >= 70

        // 2. A real deadline: name it, and use the gap if one exists.
        if isUrgent {
            let recommendation = taskRecommendation(candidate: top.candidate,
                                                     score: top.score,
                                                     gap: gap,
                                                     context: context,
                                                     prefix: nil)
            let next = scored.dropFirst().prefix(3).map {
                taskRecommendation(candidate: $0.candidate,
                                   score: $0.score,
                                   gap: nil,
                                   context: context,
                                   prefix: nil)
            }
            return FocusPlan(primary: recommendation,
                             next: Array(next),
                             generatedAt: context.now,
                             confidence: .rule)
        }

        // 3. A useful gap before the next thing: start something that is not due yet.
        if let gap = gap, gap.minutes >= 30 {
            let recommendation = taskRecommendation(candidate: top.candidate,
                                                    score: top.score,
                                                    gap: gap,
                                                    context: context,
                                                    prefix: "Use your gap")
            let next = scored.dropFirst().prefix(3).map {
                taskRecommendation(candidate: $0.candidate,
                                   score: $0.score,
                                   gap: nil,
                                   context: context,
                                   prefix: nil)
            }
            return FocusPlan(primary: recommendation,
                             next: Array(next),
                             generatedAt: context.now,
                             confidence: .rule)
        }

        // 4. Unread pile that deserves a look.
        if context.unreadCount >= 5 {
            let recommendation = FocusRecommendation(
                kind: .triage,
                headline: "Clear \(context.unreadCount) unread items",
                reason: "Nothing is due today. A short inbox pass keeps deadlines from hiding in email.",
                detailLines: ["Swipe left to file as a task", "Swipe right to archive"],
                score: 40)
            return FocusPlan(primary: recommendation,
                             next: [],
                             generatedAt: context.now,
                             confidence: .rule)
        }

        // 5. Work exists, but it can wait: still show the best next thing.
        let recommendation = taskRecommendation(candidate: top.candidate,
                                                score: top.score,
                                                gap: gap,
                                                context: context,
                                                prefix: nil)
        let next = scored.dropFirst().prefix(3).map {
            taskRecommendation(candidate: $0.candidate,
                               score: $0.score,
                               gap: nil,
                               context: context,
                               prefix: nil)
        }
        return FocusPlan(primary: recommendation,
                         next: Array(next),
                         generatedAt: context.now,
                         confidence: .rule)
    }

    // MARK: - Scoring

    static func score(_ candidate: FocusCandidate, in context: FocusContext) -> Int {
        guard !candidate.isCompleted else { return 0 }
        let now = context.now
        let cal = DateText.calendar
        let today = cal.startOfDay(for: now)
        var score = 10

        if let due = candidate.dueDate {
            let dueDay = cal.startOfDay(for: due)
            if dueDay < today {
                let overdueDays = cal.dateComponents([.day], from: dueDay, to: today).day ?? 1
                score = 100 + min(overdueDays * 5, 40)
            } else if dueDay == today {
                score = 78
            } else {
                let days = cal.dateComponents([.day], from: today, to: dueDay).day ?? 7
                if days == 1 {
                    score = 58
                } else if days <= horizonDays {
                    score = max(24, 44 - days * 2)
                } else {
                    score = 14
                }
            }
        }

        switch candidate.priority {
        case .high: score += 22
        case .medium: score += 11
        case .low: score += 3
        case .none: break
        }

        // Small jobs are worth doing when a deadline is near.
        let dueSoon = candidate.dueDate.map { due -> Bool in
            let dueDay = cal.startOfDay(for: due)
            guard let difference = cal.dateComponents([.day], from: today, to: dueDay).day else { return false }
            return difference <= 1
        } ?? false
        if candidate.estimateMinutes <= 15 && dueSoon { score += 8 }
        if candidate.estimateMinutes >= 180 && dueSoon { score += 4 }

        // Due within the hour.
        if let due = candidate.dueDate, due > now, due.timeIntervalSince(now) <= 3600 {
            score += 10
        }

        // Freebuff pushed it: it was worth a look when it arrived.
        if candidate.sourceLabel == "Freebuff" { score += 4 }

        // Sitting untouched for a long time.
        let age = now.timeIntervalSince(candidate.createdAt)
        if age > 60 * 60 * 24 * 10 { score += 3 }

        return min(score, 200)
    }

    // MARK: - Calendar gaps

    struct Gap: Equatable {
        let start: Date
        let end: Date
        let nextEventTitle: String?

        var minutes: Int {
            max(0, Int(end.timeIntervalSince(start) / 60))
        }
    }

    static func nextFreeGap(in context: FocusContext) -> Gap? {
        let cal = DateText.calendar
        let now = context.now
        let dayStart = cal.date(bySettingHour: context.dayStartHour, minute: 0, second: 0, of: now) ?? now
        let dayEnd = cal.date(bySettingHour: context.dayEndHour, minute: 0, second: 0, of: now) ?? now

        var cursor = max(now, dayStart)
        guard cursor < dayEnd else { return nil }

        let timedEvents = context.events
            .filter { !$0.isAllDay }
            .filter { cal.isDate($0.start, inSameDayAs: now) }
            .sorted { $0.start < $1.start }

        for event in timedEvents where event.end > cursor {
            if event.start.timeIntervalSince(cursor) >= Double(minimumGapMinutes * 60) {
                return Gap(start: cursor, end: event.start, nextEventTitle: event.title)
            }
            if event.end > cursor { cursor = event.end }
        }

        if dayEnd.timeIntervalSince(cursor) >= Double(minimumGapMinutes * 60) {
            return Gap(start: cursor, end: dayEnd, nextEventTitle: nil)
        }
        return nil
    }

    static func eventsToday(in context: FocusContext) -> [AgendaEvent] {
        let cal = DateText.calendar
        return context.events
            .filter { cal.isDate($0.start, inSameDayAs: context.now) || cal.isDate($0.end, inSameDayAs: context.now) }
            .sorted { $0.start < $1.start }
    }

    // MARK: - Bits and pieces

    static func urgencyReason(for candidate: FocusCandidate, now: Date) -> String {
        guard let due = candidate.dueDate else {
            return "No deadline · \(candidate.sourceLabel)"
        }
        let cal = DateText.calendar
        let today = cal.startOfDay(for: now)
        let dueDay = cal.startOfDay(for: due)

        if dueDay < today {
            let days = cal.dateComponents([.day], from: dueDay, to: today).day ?? 1
            return days == 1 ? "Overdue by a day" : "Overdue by \(days) days"
        }
        if dueDay == today {
            return "Due today · \(DateText.timeString(due))"
        }
        let days = cal.dateComponents([.day], from: today, to: dueDay).day ?? 0
        if days == 1 { return "Due tomorrow" }
        if days <= horizonDays { return "Due in \(days) days" }
        return "Due \(DateText.dateString(due))"
    }

    static func explain(_ candidate: FocusCandidate, now: Date) -> String {
        var parts: [String] = [urgencyReason(for: candidate, now: now)]
        if candidate.priority == .high { parts.append("high priority") }
        if candidate.priority == .medium { parts.append("medium priority") }
        if let project = candidate.projectName, !project.isEmpty { parts.append(project) }
        if candidate.estimateMinutes <= 15 { parts.append("\(candidate.estimateMinutes) min job") }
        return parts.joined(separator: " · ")
    }

    private static func taskRecommendation(candidate: FocusCandidate,
                                           score: Int,
                                           gap: Gap?,
                                           context: FocusContext,
                                           prefix: String?) -> FocusRecommendation {
        var headline = candidate.title
        if let prefix = prefix { headline = "\(prefix): \(candidate.title)" }

        var reason = explain(candidate, now: context.now)
        var details: [String] = []

        if let gap = gap, gap.minutes >= minimumGapMinutes {
            if let nextTitle = gap.nextEventTitle {
                reason += " · \(gap.minutes) min free before \(nextTitle)"
            } else {
                reason += " · \(gap.minutes) min free until \(String(format: "%02d:00", context.dayEndHour))"
            }
            details.append("Free from \(DateText.timeString(gap.start)) to \(DateText.timeString(gap.end))")
        }

        details.append("About \(candidate.estimateMinutes) min")
        if let project = candidate.projectName, !project.isEmpty {
            details.append(project)
        }
        details.append("From \(candidate.sourceLabel)")

        return FocusRecommendation(kind: .task,
                                   headline: headline,
                                   reason: reason,
                                   detailLines: details,
                                   taskID: candidate.id,
                                   score: score,
                                   estimatedMinutes: candidate.estimateMinutes)
    }

    private static func emptyPlan(for context: FocusContext) -> FocusPlan {
        if context.unreadCount > 0 {
            let recommendation = FocusRecommendation(
                kind: .triage,
                headline: "\(context.unreadCount) unread items",
                reason: "No tasks are open. Clear the inbox, or add the next thing you know about.",
                detailLines: ["Swipe to file or archive"],
                score: 30)
            return FocusPlan(primary: recommendation, next: [], generatedAt: context.now, confidence: .rule)
        }
        let recommendation = FocusRecommendation(
            kind: .clear,
            headline: "You are clear",
            reason: "No open tasks and nothing unread. Add a task, or connect a connector to fill this screen.",
            detailLines: [],
            score: 0)
        return FocusPlan(primary: recommendation, next: [], generatedAt: context.now, confidence: .rule)
    }
}
