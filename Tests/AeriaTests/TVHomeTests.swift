import XCTest
@testable import Aeria

/// The TV Home's shape: the top row is the quickest way back to TV.
final class TVHomeTests: XCTestCase {
    private let now = Date()
    private let url = URL(string: "https://x/s")!

    private func channel(_ id: String, _ category: String = "Sports") -> Channel {
        Channel(id: .init(rawValue: id), name: "Channel \(id)", category: category,
                streamURL: url, epgID: "\(id).epg")
    }

    private func epg(_ channels: [Channel], soonFor: [Channel] = []) -> EPGIndex {
        var index: EPGIndex = [:]
        for c in channels {
            index[c.epgID!] = [EPGEvent(channelEPGID: c.epgID!, title: "Live on \(c.id.rawValue)",
                                        start: now.addingTimeInterval(-600), stop: now.addingTimeInterval(1200))]
        }
        for c in soonFor {
            index[c.epgID!, default: []].append(
                EPGEvent(channelEPGID: c.epgID!, title: "Soon on \(c.id.rawValue)",
                         start: now.addingTimeInterval(1200), stop: now.addingTimeInterval(3600)))
        }
        return index
    }

    func testHistoryLeadsTheTopRow() {
        let lineUp = (1...6).map { channel("c\($0)") }
        let content = HomeViewModel.makeTVContent(forYou: lineUp, recent: [lineUp[4]], favorites: [lineUp[2]],
                                                  epg: epg(lineUp), now: now)
        let tv = try! XCTUnwrap(content.tv)
        XCTAssertEqual(tv.shelves.first?.id, "tv-continue")
        XCTAssertEqual(tv.shelves.first?.style, .featured)
        XCTAssertEqual(tv.shelves.first?.tiles.first?.channelID.rawValue, "c5")
        XCTAssertEqual(tv.shelves.first?.tiles.first?.programme, "Live on c5")
        XCTAssertEqual(tv.shelves.dropFirst().first?.id, "tv-favorites")
        // On Now leaves out what the top row already shows.
        let onNow = tv.shelves.first { $0.id == "tv-on-now" }
        XCTAssertFalse(onNow?.tiles.contains { $0.channelID.rawValue == "c5" } ?? true)
    }

    func testWithoutHistoryFavoritesThenLineUp() {
        let lineUp = (1...4).map { channel("c\($0)") }
        let withFavs = HomeViewModel.makeTVContent(forYou: lineUp, recent: [], favorites: [lineUp[1]],
                                                   epg: epg(lineUp), now: now)
        XCTAssertEqual(withFavs.tv?.shelves.first?.id, "tv-favorites")
        XCTAssertEqual(withFavs.tv?.shelves.first?.style, .featured)

        let fresh = HomeViewModel.makeTVContent(forYou: lineUp, recent: [], favorites: [],
                                                epg: epg(lineUp), now: now)
        XCTAssertEqual(fresh.tv?.shelves.first?.id, "tv-featured")
        XCTAssertEqual(fresh.tv?.shelves.first?.title, "On Now")
    }

    func testStartingSoonAndCategories() {
        let sports = (1...3).map { channel("s\($0)", "Sports") }
        let news = (1...3).map { channel("n\($0)", "News") }
        let lineUp = sports + news
        let content = HomeViewModel.makeTVContent(forYou: lineUp, recent: [], favorites: [],
                                                  epg: epg([], soonFor: lineUp), now: now)
        let shelves = try! XCTUnwrap(content.tv?.shelves)
        let soon = try! XCTUnwrap(shelves.first { $0.id == "tv-soon" })
        XCTAssertEqual(soon.style, .upcoming)
        XCTAssertEqual(soon.tiles.count, 6)
        let ids = shelves.map(\.id)
        XCTAssertLessThan(ids.firstIndex(of: "tv-cat-Sports")!, ids.firstIndex(of: "tv-cat-News")!)
        XCTAssertFalse(content.isEmpty)
    }

    func testProgress() {
        let tile = TVTile(id: "x", channelID: .init(rawValue: "x"), channelName: "X", logoURL: nil,
                          category: "News", programme: "P", start: now.addingTimeInterval(-600),
                          stop: now.addingTimeInterval(600), nextTitle: nil, nextStart: nil)
        XCTAssertEqual(tile.progress(at: now) ?? 0, 0.5, accuracy: 0.01)
    }
}
