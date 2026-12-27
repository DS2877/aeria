import SwiftUI

struct FavoritesView: View {
    @Environment(AppEnvironment.self) private var env
    /// TV shows your channels; Movies & Series your films and shows.
    @Environment(\.appMode) private var mode
    @State private var sections: [FavSection] = []
    @State private var path: [AppRoute] = []
    /// A favourite channel was clicked — it plays straight away.
    @State private var watching: CatalogID?
    private let channelColumns = Array(repeating: GridItem(.fixed(Metrics.wideCardWidth), spacing: Metrics.cardSpacing,
                                                           alignment: .top), count: 4)

    private let columns = Array(repeating: GridItem(.fixed(Metrics.posterWidth), spacing: Metrics.cardSpacing, alignment: .top),
                                count: 5)

    struct FavItem: Identifiable {
        let id: CatalogID
        let title: String
        let subtitle: String
        let art: URL?
        let route: AppRoute
        var ref: ArtworkRef?
        // Channels: what's on, like every other channel card.
        var now: EPGEvent?
        var quality: VideoQuality = .unknown
        var number: Int?
    }
    struct FavSection: Identifiable {
        let id: String
        let items: [FavItem]
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if sections.isEmpty, env.loadState.isImporting, !env.favorites.all().isEmpty {
                    LibraryLoadingPlaceholder()
                } else if sections.isEmpty {
                    EmptyStateView(
                        icon: "heart",
                        title: "No favorites yet",
                        message: mode == .tv
                            ? "Press and hold any channel and choose Add to Favorites — it'll show up here."
                            : "Press the heart on any movie or series and it'll show up here."
                    )
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Metrics.shelfSpacing) {
                            ScreenHeader("Favorites")
                                .padding(.horizontal, Metrics.screenMargin)

                            ForEach(sections) { section in
                                VStack(alignment: .leading, spacing: Metrics.space2) {
                                    // TV has one kind of favourite; a heading would repeat the title.
                                    if mode == .vod {
                                        SectionHeader(section.id).padding(.horizontal, Metrics.screenMargin)
                                    }
                                    if section.items.first.map({ Self.isChannel($0.route) }) == true {
                                        // Channels: wide logo cards that play on click.
                                        LazyVGrid(columns: channelColumns, alignment: .leading,
                                                  spacing: Metrics.gridSpacing) {
                                            ForEach(section.items) { item in
                                                ChannelCard(name: item.title, logoURL: item.art,
                                                            nowTitle: item.now?.title,
                                                            quality: item.quality,
                                                            nowProgress: item.now.map { $0.progress(at: .now) },
                                                            channelNumber: item.number) { watching = item.id }
                                                    .sectionEntryFocus(Self.isFirst(item, in: section, of: sections))
                                                    .contextMenu {
                                                        ChannelContextMenu(channelID: item.id) {
                                                            path.append(item.route)
                                                        }
                                                    }
                                            }
                                        }
                                        .padding(.horizontal, Metrics.screenMargin)
                                    } else {
                                        LazyVGrid(columns: columns, alignment: .leading, spacing: Metrics.gridSpacing) {
                                            ForEach(section.items) { item in
                                                PosterCard(title: item.title, subtitle: item.subtitle,
                                                           artworkURL: item.art, ref: item.ref,
                                                           action: { path.append(item.route) })
                                                .sectionEntryFocus(Self.isFirst(item, in: section, of: sections))
                                            }
                                        }
                                        .padding(.horizontal, Metrics.screenMargin)
                                    }
                                }
                            }
                        }
                        .padding(.bottom, Metrics.space7)
                    }
                }
            }
            .appThemeBackground()
            .menuReturnsToSidebar()
            .appRouteDestinations()
        }
        .liveChannelPlayer($watching)
        // Keyed on the *set* of favourites, so it reloads when you heart or
        // unheart something (including on a detail screen) and stays put —
        // scroll and focus intact — when you simply come back from one.
        // Also when the library lands (a first visit mid-import found nothing).
        .task(id: "\(env.favorites.revision)-\(env.catalogRevision)-\(mode == .tv ? env.clockRevision : 0)") { await reload() }
    }

    /// The very first card on the screen — where a sidebar click lands.
    private static func isFirst(_ item: FavItem, in section: FavSection, of all: [FavSection]) -> Bool {
        all.first?.id == section.id && section.items.first?.id == item.id
    }

    private static func isChannel(_ route: AppRoute) -> Bool {
        if case .channel = route { return true }
        return false
    }

    private func reload() async {
        let repo = env.repository
        let addedAt = Dictionary(env.favorites.all().map { ($0.itemID, $0.addedAt) },
                                 uniquingKeysWith: { a, _ in a })
        let ids = Array(addedAt.keys)
        // Most recently favourited first, within each section.
        func byRecency<T>(_ items: [T], id: (T) -> CatalogID) -> [T] {
            items.sorted { (addedAt[id($0)] ?? .distantPast) > (addedAt[id($1)] ?? .distantPast) }
        }

        let movieHits = mode == .vod ? await repo.movies(ids: ids) : []
        let seriesHits = mode == .vod ? await repo.seriesShells(ids: ids) : []
        let channelHits = mode == .tv ? await repo.channels(ids: ids) : []

        let movies = byRecency(movieHits, id: \.id).map { m in
            FavItem(id: m.id, title: m.title,
                    subtitle: [m.year.map(String.init), m.genres.first?.displayName].compactMap { $0 }.joined(separator: " · "),
                    art: m.posterURL, route: .movie(m.id),
                    ref: ArtworkRef(id: m.id, title: m.title, year: m.year, isSeries: false))
        }
        let series = byRecency(seriesHits, id: \.id).map { s in
            FavItem(id: s.id, title: s.title,
                    subtitle: s.cardSubtitle,
                    art: s.posterURL, route: .series(s.id),
                    ref: ArtworkRef(id: s.id, title: s.title, year: s.year, isSeries: true))
        }
        let t = Date()
        let epg = channelHits.isEmpty ? [:] : await repo.epgIndex(
            forEPGIDs: channelHits.compactMap(\.epgID),
            in: DateInterval(start: t.addingTimeInterval(-4 * 3600), end: t)
        )
        let channels = byRecency(channelHits, id: \.id).map { c in
            FavItem(id: c.id, title: c.name, subtitle: c.category, art: c.logoURL, route: .channel(c.id),
                    now: c.epgID.flatMap { epg.nowPlaying(forChannel: $0, at: t) },
                    quality: c.quality, number: c.sortIndex)
        }

        sections = [
            FavSection(id: "Movies", items: movies),
            FavSection(id: "Series", items: series),
            FavSection(id: "Channels", items: channels),
        ].filter { !$0.items.isEmpty }
    }
}
