//
//  QuickAddParserTests.swift
//  iPhoneOrganiserTests
//

import XCTest
@testable import iPhoneOrganiser

final class QuickAddParserTests: XCTestCase {

    private var now: Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 12
        components.day = 9
        components.hour = 10
        return DateText.calendar.date(from: components) ?? Date()
    }

    // MARK: - URL scheme

    func testParsesFullAddURL() {
        let url = URL(string: "iphoneorganiser://add?title=Essay%20plan&due=tomorrow&project=School&tags=essay,urgent&priority=high&notes=Intro")!
        let request = QuickAddParser.parse(url: url, now: now)

        XCTAssertNotNil(request)
        XCTAssertEqual(request?.title, "Essay plan")
        XCTAssertEqual(request?.projectName, "School")
        XCTAssertEqual(request?.tags, ["essay", "urgent"])
        XCTAssertEqual(request?.priority, .high)
        XCTAssertEqual(request?.notes, "Intro")
        XCTAssertNotNil(request?.dueDate)
    }

    func testParsesDateOnlyURL() {
        let url = URL(string: "iphoneorganiser://add?title=Read%20chapter&due=2026-12-14")!
        let request = QuickAddParser.parse(url: url, now: now)
        let due = try? XCTUnwrap(request?.dueDate)
        XCTAssertNotNil(due)
        XCTAssertEqual(DateText.calendar.component(.day, from: due ?? now), 14)
    }

    func testRejectsOtherSchemesAndMissingTitle() {
        XCTAssertNil(QuickAddParser.parse(url: URL(string: "https://example.com/add?title=No")!, now: now))
        XCTAssertNil(QuickAddParser.parse(url: URL(string: "iphoneorganiser://add?due=tomorrow")!, now: now))
    }

    func testIgnoresUnknownHosts() {
        XCTAssertNil(QuickAddParser.parse(url: URL(string: "iphoneorganiser://open?title=Hello")!, now: now))
    }

    // MARK: - Text intake

    func testParsesProjectTagAndPriorityFromText() {
        let request = QuickAddParser.parse(text: "Essay plan #English @essay !!", now: now)
        XCTAssertEqual(request?.title, "Essay plan")
        XCTAssertEqual(request?.projectName, "English")
        XCTAssertEqual(request?.tags, ["essay"])
        XCTAssertEqual(request?.priority, .medium)
    }

    func testParsesDueFromText() {
        let request = QuickAddParser.parse(text: "Hand in coursework by tomorrow", now: now)
        XCTAssertEqual(request?.title, "Hand in coursework")
        XCTAssertNotNil(request?.dueDate)
    }

    func testLongClipboardTextBecomesTitleAndNotes() {
        let long = String(repeating: "word ", count: 60)
        let request = QuickAddParser.parse(text: long, now: now)
        XCTAssertNotNil(request)
        XCTAssertLessThanOrEqual(request?.title.count ?? 0, 140)
        XCTAssertFalse(request?.notes.isEmpty ?? true)
    }

    func testEmptyTextIsRejected() {
        XCTAssertNil(QuickAddParser.parse(text: "   \n ", now: now))
    }

    // MARK: - Due dates

    func testParseDueUnderstandsTodayTomorrowAndWeekday() {
        XCTAssertNotNil(QuickAddParser.parseDue("today", now: now))
        XCTAssertNotNil(QuickAddParser.parseDue("tomorrow", now: now))
        XCTAssertNotNil(QuickAddParser.parseDue("fri", now: now))
        XCTAssertNotNil(QuickAddParser.parseDue("2026-12-14", now: now))
    }

    func testTomorrowWithTime() {
        let due = QuickAddParser.parseDue("tomorrow 17:30", now: now)
        XCTAssertNotNil(due)
        let components = DateText.calendar.dateComponents([.day, .hour, .minute], from: due ?? now)
        XCTAssertEqual(components.day, 10)
        XCTAssertEqual(components.hour, 17)
        XCTAssertEqual(components.minute, 30)
    }

    func testPriorityWords() {
        XCTAssertEqual(QuickAddParser.parsePriority("high"), .high)
        XCTAssertEqual(QuickAddParser.parsePriority("!!!"), .high)
        XCTAssertEqual(QuickAddParser.parsePriority("!!"), .medium)
        XCTAssertEqual(QuickAddParser.parsePriority("low"), .low)
        XCTAssertEqual(QuickAddParser.parsePriority("nonsense"), .none)
    }
}
