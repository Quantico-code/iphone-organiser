//
//  FocusPlanner.swift
//  iPhone Organiser
//
//  Glue between the SwiftData models and the pure focus rules.
//

import Foundation

extension FocusEngine {

    static func makePlan(tasks: [TaskItem],
                         inbox: [InboxItem],
                         events: [AgendaEvent],
                         now: Date = Date()) -> FocusPlan {
        let context = FocusContext(now: now,
                                   candidates: tasks.map { $0.focusCandidate(asOf: now) },
                                   events: events,
                                   unreadCount: inbox.filter { $0.isVisibleInInbox && !$0.isRead }.count)
        return plan(for: context)
    }

    static func attention(for tasks: [TaskItem], now: Date = Date()) -> [TaskItem] {
        tasks
            .filter { !$0.isCompleted }
            .sorted { lhs, rhs in
                let ls = score(lhs.focusCandidate(asOf: now),
                               in: FocusContext(now: now))
                let rs = score(rhs.focusCandidate(asOf: now),
                               in: FocusContext(now: now))
                if ls == rs { return lhs.title < rhs.title }
                return ls > rs
            }
    }

    static func planExplain(_ plan: FocusPlan) -> String {
        let next = plan.next.prefix(3).map { $0.headline }.joined(separator: " · ")
        if next.isEmpty { return plan.primary.reason }
        return plan.primary.reason + " Then: " + next
    }
}
