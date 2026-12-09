//
//  FocusEngineTests.swift
//  iPhoneOrganiserTests
//
//  The focus rules must be predictable offline, so these tests pin them down.
//

import XCTest
@testable import iPhoneOrganiser

final class FocusEngineTests: XCTestCase {

    private let calendar = DateText.calendar

    // MARK: - Helpers

    private func date(_ day: Int, hour: Int = 17) -> Date {
        let base = calendar.date(byAdding: .day, value: day, to: referenceNow) ?? referenceNow
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: base) ?? base
    }

    /// Wednesday 9 December 2026, 10:00.
    private var referenceNow: Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 12
        components.day = 9
        components.hour = 10
        components.minute = 0
        return calendar.date(from: components) ?? Date()
    }

    private func candidate(_ title: String,
                           due: Date?,
                           priority: Priority = .none,
                           estimate: Int = 30,
                           completed: Bool = false,
                           created: Date? = nil,
                           source: String = "Added by you") -> FocusCandidate {
        FocusCandidate(id: UUID(),
                       title: title,
                       dueDate: due,
                       priority: priority,
                       estimateMinutes: estimate,
                       projectName: nil,
                       isCompleted: completed,
                       sourceLabel: source,
                       tags: [],
                       createdAt: created ?? referenceNow)
    }

    // MARK: - Scoring

    func testOverdueTaskScoresHigherThanTaskDueToday() {
        let overdue = candidate("Overdue essay", due: date(-2), priority: .none)
        let dueToday = candidate("Maths paper", due: date(0, hour: 18), priority: .none)
        let context = FocusContext(now: referenceNow)

        XCTAssertGreaterThan(FocusEngine.score(overdue, in: context),
                             FocusEngine.score(dueToday, in: context))
    }

    func testHighPriorityWinsWhenDeadlinesMatch() {
        let high = candidate("UCAS draft", due: date(1), priority: .high)
        let low = candidate("Tidy notes", due: date(1), priority: .low)
        let context = FocusContext(now: referenceNow)

        XCTAssertGreaterThan(FocusEngine.score(high, in: context),
                             FocusEngine.score(low, in: context))
    }

    func testCompletedTaskScoresZero() {
        let done = candidate("Done thing", due: date(0), priority: .high, completed: true)
        XCTAssertEqual(FocusEngine.score(done, in: FocusContext(now: referenceNow)), 0)
    }

    func testScoreIsCapped() {
        let extreme = candidate("Everything at once", due: date(-9), priority: .high, estimate: 10)
        let score = FocusEngine.score(extreme, in: FocusContext(now: referenceNow))
        XCTAssertLessThanOrEqual(score, 200)
    }

    // MARK: - Plan

    func testPlanPicksTheOverdueTaskFirst() {
        let context = FocusContext(now: referenceNow,
                                   candidates: [
                                       candidate("Later thing", due: date(6)),
                                       candidate("Overdue essay", due: date(-1), priority: .high),
                                       candidate("Today thing", due: date(0, hour: 18))
                                   ],
                                   events: [],
                                   unreadCount: 0)

        let plan = FocusEngine.plan(for: context)
        XCTAssertEqual(plan.primary.headline, "Overdue essay")
        XCTAssertTrue(plan.primary.reason.contains("Overdue"))
        XCTAssertEqual(plan.confidence, .rule)
        XCTAssertFalse(plan.next.isEmpty)
    }

    func testPlanIgnoresCompletedTasks() {
        let context = FocusContext(now: referenceNow,
                                   candidates: [
                                       candidate("Finished", due: date(-3), priority: .high, completed: true),
                                       candidate("Real task", due: date(2))
                                   ])
        let plan = FocusEngine.plan(for: context)
        XCTAssertEqual(plan.primary.headline, "Real task")
    }

    func testClearDayWhenThereIsNothingToDo() {
        let context = FocusContext(now: referenceNow, candidates: [], events: [], unreadCount: 0)
        let plan = FocusEngine.plan(for: context)
        XCTAssertEqual(plan.primary.kind, .clear)
        XCTAssertTrue(plan.isEmptyDay)
    }

    func testUnreadTriageWhenNoTasksExist() {
        let context = FocusContext(now: referenceNow, candidates: [], events: [], unreadCount: 9)
        let plan = FocusEngine.plan(for: context)
        XCTAssertEqual(plan.primary.kind, .triage)
        XCTAssertTrue(plan.primary.headline.contains("9"))
    }

    // MARK: - Calendar gaps

    func testNextFreeGapBeforeNextEvent() {
        let event = AgendaEvent(id: UUID(),
                                title: "Physics lesson",
                                start: calendar.date(bySettingHour: 11, minute: 0, second: 0, of: referenceNow) ?? referenceNow,
                                end: calendar.date(bySettingHour: 12, minute: 0, second: 0, of: referenceNow) ?? referenceNow,
                                sourceLabel: "Timetable",
                                isAllDay: false,
                                location: nil)
        let context = FocusContext(now: referenceNow, events: [event])
        let gap = FocusEngine.nextFreeGap(in: context)

        XCTAssertNotNil(gap)
        XCTAssertEqual(gap?.minutes, 60)
        XCTAssertEqual(gap?.nextEventTitle, "Physics lesson")
    }

    func testNoGapWhenTheDayIsFull() {
        let start = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: referenceNow) ?? referenceNow
        let end = calendar.date(bySettingHour: 22, minute: 0, second: 0, of: referenceNow) ?? referenceNow
        let event = AgendaEvent(id: UUID(),
                                title: "All day lesson",
                                start: start,
                                end: end,
                                sourceLabel: "Timetable",
                                isAllDay: false,
                                location: nil)
        let context = FocusContext(now: referenceNow, events: [event])
        XCTAssertNil(FocusEngine.nextFreeGap(in: context))
    }

    func testGapAppearsInTheReasonWhenADeadlineIsClose() {
        let event = AgendaEvent(id: UUID(),
                                title: "Revision",
                                start: calendar.date(bySettingHour: 11, minute: 30, second: 0, of: referenceNow) ?? referenceNow,
                                end: calendar.date(bySettingHour: 12, minute: 30, second: 0, of: referenceNow) ?? referenceNow,
                                sourceLabel: "Calendar",
                                isAllDay: false,
                                location: nil)
        let context = FocusContext(now: referenceNow,
                                   candidates: [candidate("Biology write-up", due: date(0, hour: 18))],
                                   events: [event])
        let plan = FocusEngine.plan(for: context)
        XCTAssertTrue(plan.primary.reason.contains("90 min free") || plan.primary.reason.contains("min free"))
    }

    // MARK: - Events

    func testEventsTodayIgnoresOtherDays() {
        let tomorrow = AgendaEvent(id: UUID(),
                                   title: "Tomorrow",
                                   start: date(1, hour: 9),
                                   end: date(1, hour: 10),
                                   sourceLabel: "Calendar",
                                   isAllDay: false,
                                   location: nil)
        let today = AgendaEvent(id: UUID(),
                                title: "Today",
                                start: date(0, hour: 9),
                                end: date(0, hour: 10),
                                sourceLabel: "Calendar",
                                isAllDay: false,
                                location: nil)
        let context = FocusContext(now: referenceNow, events: [tomorrow, today])
        let result = FocusEngine.eventsToday(in: context)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.title, "Today")
    }
}
