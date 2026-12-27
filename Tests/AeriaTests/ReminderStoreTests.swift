import XCTest
@testable import Aeria

@MainActor
final class ReminderStoreTests: XCTestCase {
    private func store() -> ReminderStore {
        let defaults = UserDefaults(suiteName: "reminders-\(UUID().uuidString)")!
        return ReminderStore(defaults: defaults)
    }

    func testToggleAndDue() {
        let s = store()
        let channel = CatalogID(rawValue: "svt1")
        let start = Date().addingTimeInterval(30)
        XCTAssertTrue(s.toggle(channelID: channel, channelName: "SVT1", title: "Rapport", start: start))
        XCTAssertTrue(s.isSet(channelID: channel, start: start))
        // Within the minute before its start: due.
        XCTAssertEqual(s.due(at: Date())?.title, "Rapport")
        // Long before: not yet.
        XCTAssertNil(s.due(at: start.addingTimeInterval(-600)))
        // Toggling again removes it.
        XCTAssertFalse(s.toggle(channelID: channel, channelName: "SVT1", title: "Rapport", start: start))
        XCTAssertNil(s.due(at: Date()))
    }

    func testFinishedAndPastAreNotDue() {
        let s = store()
        let channel = CatalogID(rawValue: "tv4")
        XCTAssertFalse(s.toggle(channelID: channel, channelName: "TV4", title: "Past", start: Date().addingTimeInterval(-60)))
        let start = Date().addingTimeInterval(20)
        s.toggle(channelID: channel, channelName: "TV4", title: "Nyheterna", start: start)
        let due = try! XCTUnwrap(s.due(at: Date()))
        s.finish(due)
        XCTAssertNil(s.due(at: Date()))
        XCTAssertTrue(s.items.isEmpty)
    }

    func testPersists() {
        let defaults = UserDefaults(suiteName: "reminders-\(UUID().uuidString)")!
        let start = Date().addingTimeInterval(3600)
        ReminderStore(defaults: defaults).toggle(channelID: .init(rawValue: "k5"), channelName: "Kanal 5",
                                                 title: "Film", start: start)
        XCTAssertTrue(ReminderStore(defaults: defaults).isSet(channelID: .init(rawValue: "k5"), start: start))
    }
}
