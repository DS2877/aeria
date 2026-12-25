import XCTest

/// Walks every everyday path through the app with the Siri Remote and records
/// what holds focus after each press (`nav-…` attachments), plus screenshots at
/// the key stops. CI reviews these for dead ends, lost focus and wrong landings:
/// after Back, focus must be on the thing you came from.
final class NavigationAuditTests: XCTestCase {

    override func setUp() {
        continueAfterFailure = true
    }

    private let remote = XCUIRemote.shared

    // MARK: - Movies & Series

    /// Home: hero, a Continue Watching card into the player and back, a Top 10
    /// card into its detail page and back, the shelves, the rail.
    func testVODHome() {
        let app = launch(["-AeriaMode", "vod"])
        note(app, "vod-home", "launch")
        press(.right); note(app, "vod-home", "right in hero")
        press(.left)
        press(.down); note(app, "vod-home", "down to first row")
        press(.select, wait: 6); snap("nav-vod-home-player"); note(app, "vod-home", "player from resume card")
        press(.menu, wait: 4); note(app, "vod-home", "menu out of player")
        press(.down); note(app, "vod-home", "down to second row")
        press(.right); note(app, "vod-home", "right in second row")
        press(.select, wait: 5); snap("nav-vod-home-detail"); note(app, "vod-home", "detail from row")
        press(.menu, wait: 3); note(app, "vod-home", "menu back from detail")
        for i in 1...4 { press(.down); note(app, "vod-home", "down \(i)") }
        for _ in 1...8 { press(.up, wait: 1) }
        note(app, "vod-home", "back up to the top")
        press(.left); note(app, "vod-home", "left into rail")
        press(.right); note(app, "vod-home", "right back into home")
    }

    /// Movies: grid → detail → play → back → related title → back → grid.
    func testVODMovieDetail() {
        let app = launch(["-AeriaMode", "vod", "-AeriaScreenshotSection", "movies"])
        note(app, "vod-movie", "launch")
        press(.select); note(app, "vod-movie", "click movies in rail")
        press(.down); note(app, "vod-movie", "down to quick picks")
        press(.down); note(app, "vod-movie", "down to grid")
        press(.select, wait: 5); snap("nav-vod-movie-detail"); note(app, "vod-movie", "detail")
        press(.select, wait: 6); snap("nav-vod-movie-player"); note(app, "vod-movie", "player from detail")
        press(.menu, wait: 4); note(app, "vod-movie", "menu out of player")
        press(.down); note(app, "vod-movie", "detail down 1")
        press(.down); note(app, "vod-movie", "detail down 2")
        press(.down); note(app, "vod-movie", "detail down 3")
        press(.select, wait: 5); note(app, "vod-movie", "related detail")
        press(.menu, wait: 3); note(app, "vod-movie", "menu back to first detail")
        press(.menu, wait: 3); note(app, "vod-movie", "menu back to grid")
        press(.menu, wait: 2); note(app, "vod-movie", "menu: grid to top")
        press(.menu, wait: 2); note(app, "vod-movie", "menu: to rail")
    }

    /// Series: grid → show → episodes → play an episode → back.
    func testVODSeriesDetail() {
        let app = launch(["-AeriaMode", "vod", "-AeriaScreenshotSection", "series"])
        press(.select); note(app, "vod-series", "click series in rail")
        press(.down); press(.down); note(app, "vod-series", "down to grid")
        press(.select, wait: 6); snap("nav-vod-series-detail"); note(app, "vod-series", "detail")
        for i in 1...3 { press(.down); note(app, "vod-series", "detail down \(i)") }
        snap("nav-vod-series-episodes")
        press(.select, wait: 6); note(app, "vod-series", "episode player")
        press(.menu, wait: 4); note(app, "vod-series", "menu out of episode")
        press(.menu, wait: 3); note(app, "vod-series", "menu back to grid")
    }

    /// Search: type a title, move to the results, open one, come back.
    func testVODSearch() {
        let app = launch(["-AeriaMode", "vod", "-AeriaScreenshotSection", "search"])
        press(.right); note(app, "vod-search", "into search")
        type(app, "night")
        sleep(3)
        snap("nav-vod-search-results"); note(app, "vod-search", "typed")
        for i in 1...4 { press(.down); note(app, "vod-search", "down \(i)") }
        press(.select, wait: 5); note(app, "vod-search", "opened result")
        press(.menu, wait: 3); note(app, "vod-search", "menu back to results")
    }

    /// History: open an item into the player and back (the first Menu may
    /// only hide the transport bar — tvOS behaviour — so wait it out).
    func testVODHistory() {
        let app = launch(["-AeriaMode", "vod", "-AeriaScreenshotSection", "history"])
        press(.select); note(app, "vod-history", "click history")
        press(.select, wait: 9); note(app, "vod-history", "history item plays")
        press(.menu, wait: 4); note(app, "vod-history", "menu back to history")
        press(.menu, wait: 2); note(app, "vod-history", "menu to rail")
    }

    /// Settings: every control reachable top to bottom, a sheet opens and
    /// closes back onto its button.
    func testSettings() {
        // Settings is never restored at launch (by design) — walk to it.
        let app = launch(["-AeriaMode", "vod"])
        press(.left); press(.left)
        for _ in 1...6 { press(.down, wait: 1) }
        note(app, "settings", "rail on settings")
        press(.select); snap("nav-settings-top"); note(app, "settings", "click settings")
        for i in 1...10 { press(.down, wait: 1); note(app, "settings", "down \(i)") }
        snap("nav-settings-bottom")
        for _ in 1...10 { press(.up, wait: 1) }
        note(app, "settings", "back to top")
        press(.down, wait: 1); press(.down, wait: 1); note(app, "settings", "on a row")
        press(.select, wait: 3); snap("nav-settings-sheet"); note(app, "settings", "opened")
        press(.menu, wait: 3); note(app, "settings", "menu closes the sheet")
        press(.menu, wait: 2); note(app, "settings", "menu to rail")
    }

    // MARK: - TV Channels

    /// TV Home: Watch Live and back, Schedule and back, a channel card and
    /// back, the rows.
    func testTVHome() {
        let app = launch(["-AeriaMode", "tv"])
        snap("nav-tv-home-top"); note(app, "tv-home", "launch")
        press(.select, wait: 6); snap("nav-tv-player"); note(app, "tv-home", "first tile plays")
        press(.menu, wait: 4); note(app, "tv-home", "menu out of player")
        press(.right); note(app, "tv-home", "right in top row")
        press(.down); note(app, "tv-home", "down to second shelf")
        press(.select, wait: 6); note(app, "tv-home", "tile plays")
        press(.menu, wait: 4); note(app, "tv-home", "menu out of channel")
        for i in 1...5 { press(.down); note(app, "tv-home", "down \(i)") }
        snap("nav-tv-home-lower")
        press(.select, wait: 4); snap("nav-tv-home-lower-open"); note(app, "tv-home", "opened lower tile")
        press(.menu, wait: 4); note(app, "tv-home", "menu back")
        for _ in 1...6 { press(.up, wait: 1) }
        note(app, "tv-home", "back to top")
        press(.left); note(app, "tv-home", "left into rail")
    }

    /// Live TV: grid → play → back, category chips, then the rail down to the
    /// mode switch and over to Movies & Series.
    func testTVLiveAndSwitch() {
        let app = launch(["-AeriaMode", "tv", "-AeriaScreenshotSection", "liveTV"])
        press(.select); note(app, "tv-live", "click live tv")
        press(.select, wait: 6); note(app, "tv-live", "channel plays")
        press(.menu, wait: 4); note(app, "tv-live", "menu out of channel")
        press(.up); note(app, "tv-live", "up to chips")
        press(.right); press(.right); note(app, "tv-live", "right on chips")
        press(.select, wait: 2); snap("nav-tv-live-category"); note(app, "tv-live", "picked a category")
        press(.down); note(app, "tv-live", "down to grid")
        press(.menu, wait: 2); note(app, "tv-live", "menu")
        press(.menu, wait: 2); note(app, "tv-live", "menu again")
        for i in 1...5 { press(.down, wait: 1); note(app, "tv-live", "rail down \(i)") }
        press(.select, wait: 6); snap("nav-tv-switched"); note(app, "tv-live", "switch clicked")
        press(.left, wait: 2); note(app, "tv-live", "left in movies & series")
    }

    /// TV search: a channel by name, play it, back.
    func testTVSearch() {
        let app = launch(["-AeriaMode", "tv", "-AeriaScreenshotSection", "search"])
        press(.right); note(app, "tv-search", "into search")
        type(app, "aurora")
        sleep(3)
        snap("nav-tv-search-results"); note(app, "tv-search", "typed")
        for i in 1...3 { press(.down); note(app, "tv-search", "down \(i)") }
        press(.select, wait: 6); note(app, "tv-search", "opened result")
        press(.menu, wait: 4); note(app, "tv-search", "menu back")
    }

    // MARK: - Helpers

    private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AeriaScreenshots"] + args
        app.launch()
        sleep(12)
        return app
    }

    private func press(_ button: XCUIRemote.Button, wait: UInt32 = 2) {
        remote.press(button)
        sleep(wait)
    }

    private func type(_ app: XCUIApplication, _ text: String) {
        let field = app.searchFields.firstMatch
        if field.exists { field.typeText(text) } else { app.typeText(text) }
    }

    private func note(_ app: XCUIApplication, _ flow: String, _ step: String) {
        let focused = app.descendants(matching: .any)
            .element(matching: NSPredicate(format: "hasFocus == true"))
        let label = focused.exists ? "\(focused.elementType.rawValue) '\(focused.label)'" : "nothing"
        let attachment = XCTAttachment(string: "\(step): \(label)")
        attachment.name = "nav-\(flow)-\(String(format: "%03d", counter))"
        attachment.lifetime = .keepAlways
        add(attachment)
        counter += 1
    }
    private var counter = 0

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
