import Foundation

/// A single card's worth of data on the Home screen, kind-agnostic.
///
/// `Codable` so the whole shaped screen can be cached to disk and re-shown
/// instantly on the next launch (see `HomeSnapshotStore`).
public struct HomeCard: Identifiable, Sendable, Codable {
    public enum Kind: String, Sendable, Codable { case movie, series, channel }

    public let id: CatalogID
    public let kind: Kind
    public let title: String
    public let subtitle: String?
    public let artworkURL: URL?
    public let year: Int?
    public let badge: String?
    public let progress: Double?
    /// How far through the current live programme a channel card is (0…1).
    public let liveProgress: Double?
    /// Small uppercase line above the title (hero only): "2024 · Sci-Fi · 4K".
    public let eyebrow: String?
    /// For Continue Watching cards: the item that actually plays / gets marked
    /// watched (an episode or movie id), distinct from `id` (the container the
    /// card taps through to). `nil` for every other card.
    public let resumeItemID: CatalogID?
    /// Added to the library within the last `CatalogFreshness.newWindow` — shows
    /// a NEW pill.
    public let isNew: Bool

    public init(id: CatalogID, kind: Kind, title: String, subtitle: String?, artworkURL: URL?, year: Int? = nil, badge: String? = nil, progress: Double? = nil, liveProgress: Double? = nil, eyebrow: String? = nil, resumeItemID: CatalogID? = nil, isNew: Bool = false) {
        self.id = id
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.artworkURL = artworkURL
        self.year = year
        self.badge = badge
        self.progress = progress
        self.liveProgress = liveProgress
        self.eyebrow = eyebrow
        self.resumeItemID = resumeItemID
        self.isNew = isNew
    }

    /// A TMDB match reference for movie / series cards (nil for channels).
    public var artworkRef: ArtworkRef? {
        switch kind {
        case .movie:   return ArtworkRef(id: id, title: title, year: year, isSeries: false)
        case .series:  return ArtworkRef(id: id, title: title, year: year, isSeries: true)
        case .channel: return nil
        }
    }
}

public struct HomeRow: Identifiable, Sendable, Codable {
    /// How a row's cards are drawn.
    public enum Style: String, Sendable, Codable {
        /// 2:3 posters (channels draw as wide logo cards regardless).
        case poster
        /// 16:9 stills with progress — Continue Watching.
        case landscape
        /// Posters with a big rank numeral beside each — the Top 10.
        case ranked
    }

    public let id: String
    public let title: String
    public let subtitle: String?
    public let cards: [HomeCard]
    public let style: Style

    public init(id: String, title: String, subtitle: String?, cards: [HomeCard], style: Style = .poster) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.cards = cards
        self.style = style
    }
}

public struct TonightItem: Identifiable, Sendable, Codable {
    public let id: String
    public let channelID: CatalogID
    public let time: String
    public let programTitle: String
    public let channelName: String
    public let isLiveNow: Bool

    public init(id: String, channelID: CatalogID, time: String, programTitle: String,
                channelName: String, isLiveNow: Bool) {
        self.id = id
        self.channelID = channelID
        self.time = time
        self.programTitle = programTitle
        self.channelName = channelName
        self.isLiveNow = isLiveNow
    }
}

/// A channel featured at the top of the TV Home: what's on now, how far in,
/// and what's next.
public struct LiveHeroItem: Identifiable, Sendable, Codable, Hashable {
    public var id: CatalogID { channelID }
    public let channelID: CatalogID
    public let channelName: String
    public let logoURL: URL?
    public let programTitle: String
    public let programDescription: String?
    public let start: Date
    public let stop: Date
    public let nextTitle: String?
    public let nextStart: Date?
    /// Why it's featured: "Recently watched", "Your channel", "Live now".
    public let reason: String

    public init(channelID: CatalogID, channelName: String, logoURL: URL?, programTitle: String,
                programDescription: String?, start: Date, stop: Date, nextTitle: String?,
                nextStart: Date?, reason: String) {
        self.channelID = channelID
        self.channelName = channelName
        self.logoURL = logoURL
        self.programTitle = programTitle
        self.programDescription = programDescription
        self.start = start
        self.stop = stop
        self.nextTitle = nextTitle
        self.nextStart = nextStart
        self.reason = reason
    }

    public func progress(at date: Date) -> Double {
        let total = stop.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return Swift.min(1, Swift.max(0, date.timeIntervalSince(start) / total))
    }
}

public struct HomeContent: Sendable, Codable {
    public var heroes: [HomeCard]
    public var rows: [HomeRow]
    public var tonight: [TonightItem]
    /// TV Home only: the live banner.
    public var liveHeroes: [LiveHeroItem]
    /// TV Home: its own layout (`nil` in Movies & Series, and in snapshots
    /// saved before it existed).
    public var tv: TVHomeContent?

    public init(heroes: [HomeCard], rows: [HomeRow], tonight: [TonightItem], liveHeroes: [LiveHeroItem] = [],
                tv: TVHomeContent? = nil) {
        self.heroes = heroes
        self.rows = rows
        self.tonight = tonight
        self.liveHeroes = liveHeroes
        self.tv = tv
    }

    public var hero: HomeCard? { heroes.first }

    public var isEmpty: Bool { heroes.isEmpty && rows.isEmpty && liveHeroes.isEmpty && (tv?.isEmpty ?? true) }

    public static let empty = HomeContent(heroes: [], rows: [], tonight: [])
}


// MARK: - TV Home

/// One channel on the TV Home, with what's on it (or starting on it).
public struct TVTile: Identifiable, Sendable, Codable, Hashable {
    /// Unique per shelf: the same channel can sit on two shelves.
    public let id: String
    public let channelID: CatalogID
    public let channelName: String
    public let logoURL: URL?
    public let category: String
    /// The programme on now — or, on Starting Soon, the one about to start.
    public let programme: String?
    public let start: Date?
    public let stop: Date?
    public let nextTitle: String?
    public let nextStart: Date?

    public init(id: String, channelID: CatalogID, channelName: String, logoURL: URL?, category: String,
                programme: String?, start: Date?, stop: Date?, nextTitle: String?, nextStart: Date?) {
        self.id = id
        self.channelID = channelID
        self.channelName = channelName
        self.logoURL = logoURL
        self.category = category
        self.programme = programme
        self.start = start
        self.stop = stop
        self.nextTitle = nextTitle
        self.nextStart = nextStart
    }

    public func progress(at date: Date) -> Double? {
        guard let start, let stop, stop > start, date >= start else { return nil }
        return Swift.min(1, date.timeIntervalSince(start) / stop.timeIntervalSince(start))
    }
}

public struct TVShelf: Identifiable, Sendable, Codable {
    public enum Style: String, Sendable, Codable {
        /// Big 16:9 tiles — the top row.
        case featured
        /// Standard live tiles.
        case live
        /// Time-first tiles for what starts soon.
        case upcoming
    }

    public let id: String
    public let title: String
    public let subtitle: String?
    public let style: Style
    public let tiles: [TVTile]

    public init(id: String, title: String, subtitle: String?, style: Style, tiles: [TVTile]) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.style = style
        self.tiles = tiles
    }
}

public struct TVHomeContent: Sendable, Codable {
    public var shelves: [TVShelf]

    public init(shelves: [TVShelf]) { self.shelves = shelves }

    public var isEmpty: Bool { shelves.allSatisfy(\.tiles.isEmpty) }

    /// When the next programme on screen ends or starts — the screen
    /// re-shapes then.
    public func nextChange(after date: Date) -> Date? {
        shelves.flatMap(\.tiles).flatMap { [$0.stop, $0.start] }.compactMap { $0 }
            .filter { $0 > date }.min()
    }
}
