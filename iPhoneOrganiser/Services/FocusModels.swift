//
//  FocusModels.swift
//  iPhone Organiser
//
//  Plain value types for the focus rules. No SwiftData here, so the rules are
//  easy to unit test and to reason about offline.
//

import Foundation

// MARK: - Inputs

struct FocusCandidate: Identifiable, Equatable {
    let id: UUID
    let title: String
    let dueDate: Date?
    let priority: Priority
    let estimateMinutes: Int
    let projectName: String?
    let isCompleted: Bool
    let sourceLabel: String
    let tags: [String]
    let createdAt: Date
}

struct AgendaEvent: Identifiable, Equatable {
    let id: UUID
    let title: String
    let start: Date
    let end: Date
    let sourceLabel: String
    let isAllDay: Bool
    let location: String?

    var durationMinutes: Int {
        max(0, Int(end.timeIntervalSince(start) / 60))
    }
}

struct FocusContext {
    var now: Date
    var candidates: [FocusCandidate]
    var events: [AgendaEvent]
    var unreadCount: Int
    /// Local working day, in hours. A student's day, not an office day.
    var dayStartHour: Int
    var dayEndHour: Int

    init(now: Date = Date(),
         candidates: [FocusCandidate] = [],
         events: [AgendaEvent] = [],
         unreadCount: Int = 0,
         dayStartHour: Int = 8,
         dayEndHour: Int = 22) {
        self.now = now
        self.candidates = candidates
        self.events = events
        self.unreadCount = unreadCount
        self.dayStartHour = dayStartHour
        self.dayEndHour = dayEndHour
    }
}

// MARK: - Outputs

enum FocusKind: String, Equatable {
    case task
    case calendarGap
    case triage
    case clear
}

enum FocusConfidence: String {
    case rule
    case refined

    var label: String {
        switch self {
        case .rule: return "Offline rules"
        case .refined: return "Refined by your model"
        }
    }
}

struct FocusRecommendation: Identifiable, Equatable {
    let id: UUID
    let kind: FocusKind
    let headline: String
    let reason: String
    let detailLines: [String]
    let taskID: UUID?
    let score: Int
    let estimatedMinutes: Int?

    init(kind: FocusKind,
         headline: String,
         reason: String,
         detailLines: [String] = [],
         taskID: UUID? = nil,
         score: Int = 0,
         estimatedMinutes: Int? = nil) {
        self.id = UUID()
        self.kind = kind
        self.headline = headline
        self.reason = reason
        self.detailLines = detailLines
        self.taskID = taskID
        self.score = score
        self.estimatedMinutes = estimatedMinutes
    }
}

struct FocusPlan: Equatable {
    let primary: FocusRecommendation
    let next: [FocusRecommendation]
    let generatedAt: Date
    var confidence: FocusConfidence

    var isEmptyDay: Bool {
        primary.kind == .clear
    }

    static func empty(now: Date = Date()) -> FocusPlan {
        FocusPlan(primary: FocusRecommendation(kind: .clear,
                                               headline: "Nothing needs you yet",
                                               reason: "Add a task or connect a connector to get a plan."),
                  next: [],
                  generatedAt: now,
                  confidence: .rule)
    }
}
