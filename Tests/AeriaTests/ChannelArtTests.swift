import XCTest
@testable import Aeria

/// The monogram drawn when a channel has no logo.
final class ChannelArtTests: XCTestCase {
    func testSiblingChannelsGetDifferentMonograms() {
        XCTAssertEqual(ChannelArt.initials("Arena Sport 1"), "AS1")
        XCTAssertEqual(ChannelArt.initials("Arena Sport Premium"), "ASP")
    }

    func testTagsAndQualityAreIgnored() {
        XCTAssertEqual(ChannelArt.initials("SE | Aurora 1 HD"), "A1")
        XCTAssertEqual(ChannelArt.initials("Aurora2 FHD"), "A2")
    }

    func testNumberedChannelsUseTheirNumber() {
        XCTAssertEqual(ChannelArt.initials("Event 001"), "E1")
        XCTAssertEqual(ChannelArt.initials("Event 012"), "E12")
    }

    func testNeverEmptyForANamedChannel() {
        XCTAssertEqual(ChannelArt.initials("TV"), "TV")
        XCTAssertEqual(ChannelArt.initials("Nova"), "N")
    }

    /// Under a poster the quality is left out — it truncated the line.
    func testPosterLineLeavesOutQuality() {
        let movie = Movie(id: CatalogID(rawValue: "m"), title: "Nosferatu", year: 1922,
                          durationMinutes: 94, quality: .fhd, streamURL: URL(string: "https://example.com/m.mp4")!)
        XCTAssertEqual(HomeViewModel.metadataSubtitle(for: movie, quality: false), "1922 · 1h 34m")
        XCTAssertEqual(HomeViewModel.metadataSubtitle(for: movie), "1922 · 1h 34m · FHD")
    }
}
