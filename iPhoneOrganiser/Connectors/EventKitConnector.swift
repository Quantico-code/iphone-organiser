//
//  EventKitConnector.swift
//  iPhone Organiser
//
//  Apple Reminders and the calendars on this iPhone. No account, no server.
//

import Foundation
import EventKit

@MainActor
final class EventKitConnector: ConnectorProviding {

    let id = ConnectorID.reminders
    private let store = EKEventStore()

    var isConfigured: Bool { true }
    var configurationHint: String? { nil }

    // MARK: - Connection

    func connect() async throws -> String? {
        let reminders = try await requestRemindersAccess()
        let events = try await requestEventsAccess()
        guard reminders || events else {
            throw ConnectorError.denied
        }
        if reminders && events { return "Reminders and Calendar" }
        return reminders ? "Reminders" : "Calendar"
    }

    func disconnect() async {
        // iOS does not let an app take permission back. The app stops reading
        // until the user connects again.
    }

    private func requestRemindersAccess() async throws -> Bool {
        if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess { return true }
        return try await withCheckedThrowingContinuation { continuation in
            store.requestFullAccessToReminders { granted, error in
                if let error = error {
                    continuation.resume(throwing: ConnectorError.failed(error.localizedDescription))
                } else {
                    continuation.resume(returning: granted)
                }
            }
        }
    }

    private func requestEventsAccess() async throws -> Bool {
        if EKEventStore.authorizationStatus(for: .event) == .fullAccess { return true }
        return try await withCheckedThrowingContinuation { continuation in
            store.requestFullAccessToEvents { granted, error in
                if let error = error {
                    continuation.resume(throwing: ConnectorError.failed(error.localizedDescription))
                } else {
                    continuation.resume(returning: granted)
                }
            }
        }
    }

    // MARK: - Reading

    func fetchItems() async throws -> [ConnectorPayload] {
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else {
            return []
        }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil,
                                                              ending: nil,
                                                              calendars: nil)
        let reminders: [EKReminder] = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { found in
                continuation.resume(returning: found ?? [])
            }
        }

        return reminders.prefix(25).map { reminder in
            ConnectorPayload(title: reminder.title ?? "Untitled reminder",
                             summary: "Apple Reminders" + (reminder.calendar.map { " · \($0.title)" } ?? ""),
                             body: reminder.notes ?? "",
                             source: .reminders,
                             kind: .reminder,
                             receivedAt: reminder.creationDate ?? Date(),
                             author: "Reminders")
        }
    }

    /// Today's and tomorrow's events, for the Today screen.
    func agenda(from start: Date, to end: Date) -> [AgendaEvent] {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate).map { event in
            AgendaEvent(id: UUID(),
                        title: event.title ?? "Event",
                        start: event.startDate,
                        end: event.endDate,
                        sourceLabel: event.calendar?.title ?? "Calendar",
                        isAllDay: event.isAllDay,
                        location: event.location)
        }
    }
}
