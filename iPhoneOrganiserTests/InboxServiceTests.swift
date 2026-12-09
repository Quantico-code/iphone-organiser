//
//  InboxServiceTests.swift
//  iPhoneOrganiserTests
//

import XCTest
import SwiftData
@testable import iPhoneOrganiser

final class InboxServiceTests: XCTestCase {

    private var container: ModelContainer!

    override func setUpWithError() throws {
        let schema = Schema([TaskItem.self, ProjectItem.self, InboxItem.self, ConnectorAccount.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [configuration])
    }

    override func tearDownWithError() throws {
        container = nil
    }

    private func makeContext() -> ModelContext {
        ModelContext(container)
    }

    private func makeItem(_ context: ModelContext,
                          title: String = "Coursework deadline moved",
                          source: InboxSource = .outlookMail,
                          kind: InboxKind = .email,
                          sample: Bool = true) -> InboxItem {
        let item = InboxItem(title: title,
                             summary: "Dr Whitfield · English",
                             body: "The deadline is Friday.",
                             source: source,
                             kind: kind,
                             authorName: "Dr Whitfield",
                             isSample: sample)
        context.insert(item)
        return item
    }

    // MARK: - Filing

    @MainActor
    func testFileAsTaskArchivesTheItemAndLinksTheTask() throws {
        let context = makeContext()
        let item = makeItem(context)

        let task = InboxService.fileAsTask(item, context: context)

        XCTAssertEqual(task.title, "Coursework deadline moved")
        XCTAssertTrue(item.isArchived)
        XCTAssertTrue(item.isRead)
        XCTAssertEqual(item.filedTaskID, task.id)
        XCTAssertFalse(item.isVisibleInInbox)
    }

    @MainActor
    func testFileAsTaskSuggestsAProjectAndHighPriority() throws {
        let context = makeContext()
        let project = ProjectItem(name: "School")
        context.insert(project)

        let item = makeItem(context, title: "Biology coursework deadline")
        let task = InboxService.fileAsTask(item, context: context, projects: [project])

        XCTAssertEqual(task.project?.name, "School")
        XCTAssertEqual(task.priority, .high)
        XCTAssertTrue(task.tags.contains("outlook"))
    }

    // MARK: - Intake

    @MainActor
    func testAddTaskCreatesAMissingProject() throws {
        let context = makeContext()
        var request = QuickAddRequest(title: "Finish UCAS draft")
        request.projectName = "UCAS"

        let task = try XCTUnwrap(InboxService.addTask(from: request, context: context))

        XCTAssertEqual(task.project?.name, "UCAS")
        let projects = try context.fetch(FetchDescriptor<ProjectItem>())
        XCTAssertEqual(projects.count, 1)
    }

    @MainActor
    func testEmptyRequestIsRejected() throws {
        let context = makeContext()
        let request = QuickAddRequest(title: "   ")
        XCTAssertNil(InboxService.addTask(from: request, context: context))
    }

    @MainActor
    func testDuplicateInboxItemsAreSkipped() throws {
        let context = makeContext()

        let first = InboxService.addInboxItem(title: "Library book due",
                                              summary: "Reminders",
                                              source: .reminders,
                                              kind: .reminder,
                                              context: context)
        let second = InboxService.addInboxItem(title: "Library book due",
                                               summary: "Reminders, again",
                                               source: .reminders,
                                               kind: .reminder,
                                               context: context)

        XCTAssertNotNil(first)
        XCTAssertEqual(first?.id, second?.id)
        let all = try context.fetch(FetchDescriptor<InboxItem>())
        XCTAssertEqual(all.count, 1)
    }

    @MainActor
    func testBlankInboxItemsAreRejected() throws {
        let context = makeContext()
        let item = InboxService.addInboxItem(title: "  ",
                                             summary: "",
                                             source: .github,
                                             kind: .issue,
                                             context: context)
        XCTAssertNil(item)
    }

    // MARK: - Snooze and archive

    @MainActor
    func testSnoozeHidesTheItem() throws {
        let context = makeContext()
        let item = makeItem(context)
        InboxService.snooze(item, until: Date().addingTimeInterval(3600), context: context)

        XCTAssertFalse(item.isVisibleInInbox)
        XCTAssertTrue(item.isRead)
    }

    @MainActor
    func testArchiveHidesTheItem() throws {
        let context = makeContext()
        let item = makeItem(context)
        InboxService.archive(item, context: context)
        XCTAssertTrue(item.isArchived)
        XCTAssertFalse(item.isVisibleInInbox)
    }

    @MainActor
    func testClearSamplesRemovesOnlySampleItems() throws {
        let context = makeContext()
        _ = makeItem(context, title: "Sample one", sample: true)
        _ = makeItem(context, title: "Real one", sample: false)

        InboxService.clearSamples(context: context)

        let remaining = try context.fetch(FetchDescriptor<InboxItem>())
        XCTAssertEqual(remaining.count, 1)
        XCTAssertEqual(remaining.first?.title, "Real one")
    }

    // MARK: - Reading score

    func testAssignmentOutranksAnOldArticle() {
        let assignment = InboxItem(title: "Biology write-up due Monday",
                                   summary: "School feed",
                                   source: .schoolFeed,
                                   kind: .assignment,
                                   receivedAt: Date(),
                                   isRead: false)
        let article = InboxItem(title: "A blog post",
                                summary: "Feed",
                                source: .rss,
                                kind: .article,
                                receivedAt: Date().addingTimeInterval(-60 * 60 * 72),
                                isRead: false)
        XCTAssertGreaterThan(assignment.readingScore, article.readingScore)
    }
}
