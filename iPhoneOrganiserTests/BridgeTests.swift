//
//  BridgeTests.swift
//  iPhoneOrganiserTests
//
//  The bridge wire format and the tolerant date parsing behind it.
//

import XCTest
@testable import iPhoneOrganiser

final class BridgeTests: XCTestCase {

    // MARK: - Items

    func testDecodesASingleBridgeItem() throws {
        let json = """
        [{
          "id": "6F9619FF-8B86-D011-B42D-00C04FC964FF",
          "title": "Two deadlines clash on Thursday",
          "body": "Move the UCAS draft by a day.",
          "source": "freebuff",
          "kind": "signal",
          "due": "2026-12-10T17:00:00Z",
          "url": "https://example.com/plan"
        }]
        """
        let items = try JSONDecoder().decode([BridgeItem].self, from: Data(json.utf8))

        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.title, "Two deadlines clash on Thursday")
        XCTAssertEqual(items.first?.kind, .signal)
        XCTAssertNotNil(items.first?.due)
        XCTAssertEqual(items.first?.url, "https://example.com/plan")
    }

    func testAcceptsAWrappedList() throws {
        let json = """
        { "items": [ { "title": "Check the timetable", "kind": "email" } ] }
        """
        let wrapper = try JSONDecoder().decode(TestWrapper.self, from: Data(json.utf8))
        XCTAssertEqual(wrapper.items.count, 1)
        XCTAssertEqual(wrapper.items.first?.title, "Check the timetable")
        XCTAssertNil(wrapper.items.first?.due)
    }

    /// The app accepts either shape, so mirror the wrapper it uses.
    private struct TestWrapper: Decodable {
        let items: [BridgeItem]
    }

    func testUnknownKindFallsBackToSignal() throws {
        let json = """
        [{ "title": "Odd item", "kind": "telepathy" }]
        """
        let items = try JSONDecoder().decode([BridgeItem].self, from: Data(json.utf8))
        XCTAssertEqual(items.first?.kind, .signal)
    }

    func testMissingTitleFailsLoudly() {
        let json = """
        [{ "body": "no title" }]
        """
        XCTAssertThrowsError(try JSONDecoder().decode([BridgeItem].self, from: Data(json.utf8)))
    }

    // MARK: - Health

    func testHealthIsOKWhenStatusIsMissing() throws {
        let health = try JSONDecoder().decode(BridgeHealth.self, from: Data("{}".utf8))
        XCTAssertTrue(health.isOK)
    }

    func testHealthReadsTheQueue() throws {
        let json = """
        { "status": "ok", "name": "freebuff-bridge", "queued": 3 }
        """
        let health = try JSONDecoder().decode(BridgeHealth.self, from: Data(json.utf8))
        XCTAssertTrue(health.isOK)
        XCTAssertEqual(health.queued, 3)
    }

    // MARK: - Dates

    func testGraphDateParsesFractionalSeconds() {
        let date = GraphDate.parse("2026-12-09T09:00:00.0000000Z")
        XCTAssertNotNil(date)
        let components = DateText.calendar.dateComponents(in: TimeZone(identifier: "UTC")!, from: date ?? Date())
        XCTAssertEqual(components.day, 9)
        XCTAssertEqual(components.hour, 9)
    }

    func testGraphDateParsesPlainDateTime() {
        let date = GraphDate.parse("2026-12-09T09:30:00")
        XCTAssertNotNil(date)
    }

    func testGraphDateRejectsNonsense() {
        XCTAssertNil(GraphDate.parse("not a date"))
        XCTAssertNil(GraphDate.parse(nil))
    }

    func testBridgeDateAcceptsPlainWords() {
        XCTAssertNotNil(BridgeItem.parseDate("tomorrow"))
        XCTAssertNil(BridgeItem.parseDate("whenever"))
    }
}
