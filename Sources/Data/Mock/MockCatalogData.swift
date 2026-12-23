import Foundation

/// A deliberately *messy* raw catalog — the kind of data real IPTV providers
/// hand over. The Normalizer's job is to make this presentable. Used by the
/// Simulator build and by tests.
public enum MockCatalogData {

    public static let providerID = "mock-provider-1"

    public static func rawCatalog(now: Date = .now) -> RawCatalog {
        RawCatalog(
            providerID: providerID,
            channels: channels.map { withPlayableStream($0) },
            vod: movies.enumerated().map { withPlayableStream($1, index: $0) },
            seriesEpisodes: episodes.enumerated().map { withPlayableStream($1, index: $0) },
            epg: epg(now: now)
        )
    }

    // MARK: - Real streams for the Simulator build

    /// Apple's own public HLS reference streams — rock-solid for the Simulator
    /// and App Store review. Real providers supply their own URLs; nothing here
    /// is bundled content.
    static let testStreams: [String] = [
        "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8",
        "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8",
        "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_4x3/bipbop_4x3_variant.m3u8",
        "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_16x9/bipbop_16x9_variant.m3u8",
    ]

    private static func stream(_ index: Int) -> String {
        testStreams[((index % testStreams.count) + testStreams.count) % testStreams.count]
    }

    private static func withPlayableStream(_ c: RawChannel) -> RawChannel {
        let idx = Int(StableHash.hash(c.providerKey) % UInt64(testStreams.count))
        return RawChannel(providerKey: c.providerKey, displayName: c.displayName, groupTitle: c.groupTitle,
                          logo: c.logo, tvgID: c.tvgID, streamURL: stream(idx))
    }

    private static func withPlayableStream(_ v: RawVODItem, index: Int) -> RawVODItem {
        RawVODItem(providerKey: v.providerKey, name: v.name, groupTitle: v.groupTitle, logo: v.logo,
                   streamURL: stream(index), plot: v.plot, genreText: v.genreText,
                   releaseDate: v.releaseDate, durationSecs: v.durationSecs, cast: v.cast, director: v.director,
                   // Staggered so "Recently Added" and the hero have a real order.
                   addedAt: Date().addingTimeInterval(-Double(index) * 6 * 3600))
    }

    private static func withPlayableStream(_ e: RawSeriesEpisode, index: Int) -> RawSeriesEpisode {
        RawSeriesEpisode(providerKey: e.providerKey, name: e.name, groupTitle: e.groupTitle, logo: e.logo,
                         streamURL: stream(index), plot: e.plot, explicitSeriesName: e.explicitSeriesName,
                         explicitSeason: e.explicitSeason, explicitEpisode: e.explicitEpisode)
    }

    // MARK: - Channels (messy names on purpose)

    // Fictional channels only — no real broadcaster names, logos or shows,
    // so the demo never suggests access to anyone's licensed content.
    static let channels: [RawChannel] = [
        RawChannel(providerKey: "ch-aurora1", displayName: "SE | Aurora 1 HD [1080p]", groupTitle: "Sweden | General", logo: nil, tvgID: "aurora1.se", streamURL: "https://example.com/live/ch-aurora1.m3u8"),
        RawChannel(providerKey: "ch-aurora2", displayName: "Aurora2.HD Sweden", groupTitle: "Sweden | General", logo: nil, tvgID: "aurora2.se", streamURL: "https://example.com/live/ch-aurora2.m3u8"),
        RawChannel(providerKey: "ch-nova", displayName: "Nova HD", groupTitle: "SE: Entertainment", logo: nil, tvgID: "nova.se", streamURL: "https://example.com/live/ch-nova.m3u8"),
        RawChannel(providerKey: "ch-nova-2", displayName: "SE | Nova FHD", groupTitle: "Sweden", logo: nil, tvgID: "nova.se", streamURL: "https://example.com/live/ch-nova-2.m3u8"),
        RawChannel(providerKey: "ch-kanalnorr", displayName: "Kanal Norr [SE] 1080P", groupTitle: "Sweden | Entertainment", logo: nil, tvgID: "kanalnorr.se", streamURL: "https://example.com/live/ch-kanalnorr.m3u8"),
        RawChannel(providerKey: "ch-polar6", displayName: "Polar 6 SD", groupTitle: "Sweden", logo: nil, tvgID: "polar6.se", streamURL: "https://example.com/live/ch-polar6.m3u8"),
        RawChannel(providerKey: "ch-auroranews", displayName: "Aurora Nyheter HD", groupTitle: "News", logo: nil, tvgID: "auroranyheter.se", streamURL: "https://example.com/live/ch-auroranews.m3u8"),
        RawChannel(providerKey: "ch-liberty", displayName: "US | Liberty News International FHD", groupTitle: "News", logo: nil, tvgID: "libertynews.us", streamURL: "https://example.com/live/ch-liberty.m3u8"),
        RawChannel(providerKey: "ch-albionnews", displayName: "UK: Albion NEWS HD", groupTitle: "News", logo: nil, tvgID: "albionnews.uk", streamURL: "https://example.com/live/ch-albionnews.m3u8"),
        RawChannel(providerKey: "ch-albion1", displayName: "UK | Albion One HD", groupTitle: "United Kingdom | General", logo: nil, tvgID: "albion1.uk", streamURL: "https://example.com/live/ch-albion1.m3u8"),
        RawChannel(providerKey: "ch-arena1", displayName: "Arena Sport 1 HD Sweden", groupTitle: "Sport", logo: nil, tvgID: "arenasport1.se", streamURL: "https://example.com/live/ch-arena1.m3u8"),
        RawChannel(providerKey: "ch-arenapremium", displayName: "SE | Arena Sport Premium UHD", groupTitle: "Sweden | Sports", logo: nil, tvgID: "arenapremium.se", streamURL: "https://example.com/live/ch-arenapremium.m3u8"),
        RawChannel(providerKey: "ch-terra", displayName: "Terra Explorer HD [MULTI]", groupTitle: "Documentary", logo: nil, tvgID: "terra", streamURL: "https://example.com/live/ch-terra.m3u8"),
        RawChannel(providerKey: "ch-odyssey", displayName: "Odyssey Channel FHD", groupTitle: "Documentary", logo: nil, tvgID: "odyssey", streamURL: "https://example.com/live/ch-odyssey.m3u8"),
        RawChannel(providerKey: "ch-juniper", displayName: "SE | Juniper Kids HD", groupTitle: "Sweden | Kids", logo: nil, tvgID: "juniper.se", streamURL: "https://example.com/live/ch-juniper.m3u8"),
        RawChannel(providerKey: "ch-pixie", displayName: "Pixie Channel HD", groupTitle: "Kids", logo: nil, tvgID: "pixie", streamURL: "https://example.com/live/ch-pixie.m3u8"),
        RawChannel(providerKey: "ch-echo", displayName: "Echo 00s HD", groupTitle: "Music", logo: nil, tvgID: "echo00s", streamURL: "https://example.com/live/ch-echo.m3u8"),
        RawChannel(providerKey: "ch-fjord1", displayName: "NO | Fjord 1 HD", groupTitle: "Norway | General", logo: nil, tvgID: "fjord1.no", streamURL: "https://example.com/live/ch-fjord1.m3u8"),
        RawChannel(providerKey: "ch-kyst1", displayName: "DK | Kyst 1 HD", groupTitle: "Denmark | General", logo: nil, tvgID: "kyst1.dk", streamURL: "https://example.com/live/ch-kyst1.m3u8"),
        RawChannel(providerKey: "ch-taiga1", displayName: "FI | Taiga 1 HD", groupTitle: "Finland | General", logo: nil, tvgID: "taiga1.fi", streamURL: "https://example.com/live/ch-taiga1.m3u8"),
    ]

    // MARK: - Movies
    //
    // All public-domain titles (real TMDB matches, so the demo shows real
    // posters / cast) wrapped in the kind of messy provider formatting the
    // Normalizer exists to clean up. Nothing here is bundled — playback uses
    // Apple's public HLS reference streams.

    static let movies: [RawVODItem] = [
        RawVODItem(providerKey: "m-notld", name: "VOD: Night of the Living Dead (1968) 1080p", groupTitle: "Movies | Horror", logo: nil, streamURL: "https://example.com/vod/notld.mp4", plot: "A disparate group of strangers barricade themselves in a farmhouse as the recently dead rise and attack the living.", genreText: "Horror, Thriller", releaseDate: "1968-10-01", durationSecs: 96 * 60, cast: "Duane Jones, Judith O'Dea", director: "George A. Romero"),
        RawVODItem(providerKey: "m-nosferatu", name: "Nosferatu 1922 [SilentFilm] Restored 1080p", groupTitle: "Movies | Horror", logo: nil, streamURL: "https://example.com/vod/nosferatu.mp4", plot: "The vampire Count Orlok expresses interest in a new residence and a real-estate agent's wife.", genreText: "Horror, Fantasy", releaseDate: "1922", durationSecs: 94 * 60, cast: "Max Schreck, Greta Schröder", director: "F. W. Murnau"),
        RawVODItem(providerKey: "m-metropolis", name: "Metropolis.1927.Restored.2160p", groupTitle: "Movies | Sci-Fi", logo: nil, streamURL: "https://example.com/vod/metropolis.mp4", plot: "In a futuristic city sharply divided between the working class and the city planners, the son of the city's mastermind falls in love with a working-class prophet.", genreText: "Sci-Fi, Drama", releaseDate: "1927-01-10", durationSecs: 153 * 60, cast: "Brigitte Helm, Alfred Abel", director: "Fritz Lang"),
        RawVODItem(providerKey: "m-caligari", name: "The Cabinet of Dr. Caligari [1920] EN SweSub", groupTitle: "Horror", logo: nil, streamURL: "https://example.com/vod/caligari.mp4", plot: "A hypnotist uses a somnambulist to commit murders in a small German town.", genreText: "Horror, Thriller, Mystery", releaseDate: "1920", durationSecs: 76 * 60, cast: "Werner Krauss, Conrad Veidt", director: "Robert Wiene"),
        RawVODItem(providerKey: "m-charade", name: "Charade (1963) 1080p MULTI", groupTitle: "Movies | Mystery", logo: nil, streamURL: "https://example.com/vod/charade.mp4", plot: "Romance and suspense in Paris as a woman is pursued by several men who want a fortune her murdered husband stole.", genreText: "Mystery, Comedy, Romance", releaseDate: "1963-12-05", durationSecs: 113 * 60, cast: "Cary Grant, Audrey Hepburn, Walter Matthau", director: "Stanley Donen"),
        RawVODItem(providerKey: "m-hisgirlfriday", name: "His Girl Friday 1940 720p", groupTitle: "Comedy", logo: nil, streamURL: "https://example.com/vod/hisgirlfriday.mp4", plot: "A newspaper editor uses every trick in the book to keep his ace reporter ex-wife from remarrying.", genreText: "Comedy, Drama, Romance", releaseDate: "1940-01-11", durationSecs: 92 * 60, cast: "Cary Grant, Rosalind Russell", director: "Howard Hawks"),
        RawVODItem(providerKey: "m-thegeneral", name: "The General (1926) - Buster Keaton - Restored 1080p", groupTitle: "Movies | Comedy", logo: nil, streamURL: "https://example.com/vod/thegeneral.mp4", plot: "During America's Civil War, Union spies steal an engineer's beloved locomotive, with his girl aboard.", genreText: "Comedy, Action, Adventure", releaseDate: "1926-12-31", durationSecs: 67 * 60, cast: "Buster Keaton, Marion Mack", director: "Buster Keaton"),
        RawVODItem(providerKey: "m-carnival", name: "Carnival of Souls.1962.SweSub.1080p", groupTitle: "Movies | Horror", logo: nil, streamURL: "https://example.com/vod/carnival.mp4", plot: "After a traumatic accident, a woman becomes drawn to a mysterious abandoned carnival.", genreText: "Horror, Mystery", releaseDate: "1962", durationSecs: 78 * 60, cast: "Candace Hilligoss", director: "Herk Harvey"),
        RawVODItem(providerKey: "m-doa", name: "D.O.A. (1949) film noir 1080p", groupTitle: "Movies | Thriller", logo: nil, streamURL: "https://example.com/vod/doa.mp4", plot: "Told in flashback, a fatally poisoned man tries to find out who killed him and why.", genreText: "Crime, Drama, Thriller", releaseDate: "1949-04-30", durationSecs: 83 * 60, cast: "Edmond O'Brien, Pamela Britton", director: "Rudolph Maté"),
        RawVODItem(providerKey: "m-detour", name: "Detour 1945 [Noir] SweSub", groupTitle: "Thriller", logo: nil, streamURL: "https://example.com/vod/detour.mp4", plot: "A hitchhiking musician is dragged into a spiral of blackmail and death on the road to Los Angeles.", genreText: "Crime, Drama, Thriller", releaseDate: "1945", durationSecs: 68 * 60, cast: "Tom Neal, Ann Savage", director: "Edgar G. Ulmer"),
        RawVODItem(providerKey: "m-plan9", name: "Plan 9 from Outer Space (1959) 720p", groupTitle: "Movies | Sci-Fi", logo: nil, streamURL: "https://example.com/vod/plan9.mp4", plot: "Aliens resurrect the dead as part of a plan to stop humanity from creating a doomsday weapon.", genreText: "Sci-Fi, Horror", releaseDate: "1959", durationSecs: 79 * 60, cast: "Gregory Walcott, Bela Lugosi", director: "Ed Wood"),
        RawVODItem(providerKey: "m-haxan", name: "SE | Häxan (1922) SWE SweSub 1080p", groupTitle: "Movies | Documentary", logo: nil, streamURL: "https://example.com/vod/haxan.mp4", plot: "A hybrid of documentary and dramatised sequences traces the history of witchcraft and superstition.", genreText: "Documentary, Horror", releaseDate: "1922-09-18", durationSecs: 105 * 60, cast: "Benjamin Christensen", director: "Benjamin Christensen"),
        RawVODItem(providerKey: "m-trip-moon", name: "A Trip to the Moon (1902) short film restored", groupTitle: "Movies | Sci-Fi", logo: nil, streamURL: "https://example.com/vod/tripmoon.mp4", plot: "A group of astronomers travel to the Moon in a cannon-propelled capsule.", genreText: "Sci-Fi, Adventure, Fantasy", releaseDate: "1902", durationSecs: 15 * 60, cast: "Georges Méliès", director: "Georges Méliès"),
        RawVODItem(providerKey: "m-sherlockjr", name: "Sherlock Jr. 1924 Buster Keaton 1080p", groupTitle: "Comedy", logo: nil, streamURL: "https://example.com/vod/sherlockjr.mp4", plot: "A film projectionist and aspiring detective is framed by a rival and dreams his way into the movie on screen.", genreText: "Comedy, Romance, Action", releaseDate: "1924-04-21", durationSecs: 45 * 60, cast: "Buster Keaton, Kathryn McGuire", director: "Buster Keaton"),
        RawVODItem(providerKey: "m-dementia13", name: "Dementia 13 (1963) Coppola 1080p", groupTitle: "Movies | Horror", logo: nil, streamURL: "https://example.com/vod/dementia13.mp4", plot: "An axe murderer terrorises an Irish family gathered at their castle estate.", genreText: "Horror, Thriller", releaseDate: "1963", durationSecs: 75 * 60, cast: "William Campbell, Luana Anders", director: "Francis Ford Coppola"),
        RawVODItem(providerKey: "m-phantom", name: "The Phantom of the Opera (1925) Restored 1080p", groupTitle: "Movies | Horror", logo: nil, streamURL: "https://example.com/vod/phantom.mp4", plot: "A disfigured composer haunts the Paris Opera House and falls obsessively in love with a young soprano.", genreText: "Horror, Drama", releaseDate: "1925-11-25", durationSecs: 93 * 60, cast: "Lon Chaney, Mary Philbin", director: "Rupert Julian"),
        RawVODItem(providerKey: "m-whitezombie", name: "White Zombie 1932 [Lugosi] SweSub 1080p", groupTitle: "Horror", logo: nil, streamURL: "https://example.com/vod/whitezombie.mp4", plot: "A young man turns to a sinister voodoo master to win the woman he loves, with monstrous consequences.", genreText: "Horror", releaseDate: "1932-07-28", durationSecs: 67 * 60, cast: "Bela Lugosi, Madge Bellamy", director: "Victor Halperin"),
        RawVODItem(providerKey: "m-hauntedhill", name: "House on Haunted Hill (1959) Vincent Price 1080p", groupTitle: "Movies | Horror", logo: nil, streamURL: "https://example.com/vod/hauntedhill.mp4", plot: "An eccentric millionaire offers five guests $10,000 each to survive a night in a haunted house.", genreText: "Horror, Mystery, Thriller", releaseDate: "1959-02-17", durationSecs: 75 * 60, cast: "Vincent Price, Carol Ohmart", director: "William Castle"),
        RawVODItem(providerKey: "m-littleshop", name: "The Little Shop of Horrors 1960 720p", groupTitle: "Movies | Comedy", logo: nil, streamURL: "https://example.com/vod/littleshop.mp4", plot: "A clumsy flower-shop assistant cultivates a plant that feeds on human blood.", genreText: "Comedy, Horror", releaseDate: "1960-08-05", durationSecs: 72 * 60, cast: "Jonathan Haze, Jackie Joseph", director: "Roger Corman"),
        RawVODItem(providerKey: "m-lastman", name: "The Last Man on Earth (1964) [Sci-Fi] 1080p", groupTitle: "Movies | Sci-Fi", logo: nil, streamURL: "https://example.com/vod/lastman.mp4", plot: "The sole survivor of a plague that turned humanity into vampires hunts the infected by day and barricades himself by night.", genreText: "Sci-Fi, Horror, Drama", releaseDate: "1964-03-08", durationSecs: 86 * 60, cast: "Vincent Price, Franca Bettoia", director: "Ubaldo Ragona"),
        RawVODItem(providerKey: "m-mclintock", name: "SE | McLintock! (1963) John Wayne SweSub 1080p", groupTitle: "Movies | Western", logo: nil, streamURL: "https://example.com/vod/mclintock.mp4", plot: "A wealthy cattle baron tries to keep the peace among homesteaders, politicians and his estranged wife.", genreText: "Western, Comedy, Romance", releaseDate: "1963-11-13", durationSecs: 127 * 60, cast: "John Wayne, Maureen O'Hara", director: "Andrew V. McLaglen"),
        RawVODItem(providerKey: "m-thekid", name: "The Kid 1921 - Chaplin - Restored 1080p", groupTitle: "Comedy", logo: nil, streamURL: "https://example.com/vod/thekid.mp4", plot: "The Tramp raises an abandoned child, and the pair scrape a living until the boy's mother reappears.", genreText: "Comedy, Drama, Family", releaseDate: "1921-02-06", durationSecs: 68 * 60, cast: "Charlie Chaplin, Jackie Coogan", director: "Charlie Chaplin"),
        RawVODItem(providerKey: "m-stranger", name: "The Stranger (1946) Orson Welles [Noir] 1080p", groupTitle: "Movies | Thriller", logo: nil, streamURL: "https://example.com/vod/stranger.mp4", plot: "A war-crimes investigator tracks a fugitive Nazi to a quiet Connecticut town where he has built a new life.", genreText: "Thriller, Crime, Drama", releaseDate: "1946-05-25", durationSecs: 95 * 60, cast: "Orson Welles, Edward G. Robinson, Loretta Young", director: "Orson Welles"),
        RawVODItem(providerKey: "m-scarletstreet", name: "Scarlet Street 1945 [Fritz Lang] SweSub", groupTitle: "Thriller", logo: nil, streamURL: "https://example.com/vod/scarletstreet.mp4", plot: "A mild-mannered cashier and amateur painter is ensnared by a manipulative young woman and her boyfriend.", genreText: "Crime, Drama, Thriller", releaseDate: "1945-12-28", durationSecs: 102 * 60, cast: "Edward G. Robinson, Joan Bennett", director: "Fritz Lang"),
        RawVODItem(providerKey: "m-hitchhiker", name: "The Hitch-Hiker (1953) Ida Lupino 720p", groupTitle: "Movies | Thriller", logo: nil, streamURL: "https://example.com/vod/hitchhiker.mp4", plot: "Two friends on a fishing trip pick up a hitchhiker who turns out to be a spree killer.", genreText: "Crime, Thriller, Drama", releaseDate: "1953-03-20", durationSecs: 71 * 60, cast: "Edmond O'Brien, Frank Lovejoy", director: "Ida Lupino"),
        RawVODItem(providerKey: "m-gulliver", name: "Gulliver's Travels (1939) Fleischer [Animation] 1080p", groupTitle: "Movies | Animation", logo: nil, streamURL: "https://example.com/vod/gulliver.mp4", plot: "Shipwrecked Gulliver washes ashore in Lilliput and tries to stop a war between two tiny kingdoms.", genreText: "Animation, Family, Adventure, Fantasy", releaseDate: "1939-12-22", durationSecs: 76 * 60, cast: "Sam Parker, Pinto Colvig", director: "Dave Fleischer"),
        RawVODItem(providerKey: "m-meetjohndoe", name: "Meet John Doe 1941 Frank Capra 1080p", groupTitle: "Movies | Drama", logo: nil, streamURL: "https://example.com/vod/meetjohndoe.mp4", plot: "A newspaper invents a everyman hero to boost circulation, then has to find a man to play him.", genreText: "Comedy, Drama, Romance", releaseDate: "1941-05-03", durationSecs: 122 * 60, cast: "Gary Cooper, Barbara Stanwyck", director: "Frank Capra"),
    ]

    // MARK: - Series episodes (structure must be reconstructed from names)
    //
    // Public-domain vintage TV so the reconstruction demo works without any
    // rights questions. Playback uses Apple's public HLS reference streams.

    static let episodes: [RawSeriesEpisode] = [
        RawSeriesEpisode(providerKey: "e-holmes-s01e01", name: "Sherlock Holmes (1954) S01E01 - The Case of the Cunningham Heritage 1080p", groupTitle: "Series | Mystery", logo: nil, streamURL: "https://example.com/series/holmes/s01e01.mp4", plot: "Holmes and Watson meet for the first time and take on a double murder."),
        RawSeriesEpisode(providerKey: "e-holmes-s01e02", name: "Sherlock Holmes 1x02 - The Case of Lady Beryl", groupTitle: "Series | Mystery", logo: nil, streamURL: "https://example.com/series/holmes/s01e02.mp4", plot: "A noblewoman confesses to a murder Holmes is certain she did not commit."),
        RawSeriesEpisode(providerKey: "e-holmes-s01e03", name: "Sherlock Holmes - Season 1 Episode 3 - The Case of the Pennsylvania Gun", groupTitle: "Series | Mystery", logo: nil, streamURL: "https://example.com/series/holmes/s01e03.mp4", plot: "An American feud follows an immigrant to London."),
        RawSeriesEpisode(providerKey: "e-cisco-s01e01", name: "The Cisco Kid S01E01 - Boomerang [Color] 720p", groupTitle: "Series | Western", logo: nil, streamURL: "https://example.com/series/cisco/s01e01.mp4", plot: "Cisco and Pancho clear a young man wrongly accused of robbery."),
        RawSeriesEpisode(providerKey: "e-cisco-s01e02", name: "The Cisco Kid 1x02 - The Will", groupTitle: "Series | Western", logo: nil, streamURL: "https://example.com/series/cisco/s01e02.mp4", plot: "A forged will threatens to cheat a widow out of her ranch."),
        RawSeriesEpisode(providerKey: "e-cisco-s02e01", name: "The Cisco Kid S02E01 - Bell of Santa Margarita 720p", groupTitle: "Series | Western", logo: nil, streamURL: "https://example.com/series/cisco/s02e01.mp4", plot: "Cisco and Pancho protect a mission's silver bell from thieves."),
        RawSeriesEpisode(providerKey: "e-osb-s01e01", name: "One Step Beyond S01E01 - The Bride Possessed", groupTitle: "Series | Mystery", logo: nil, streamURL: "https://example.com/series/osb/s01e01.mp4", plot: "A newlywed woman begins speaking in the voice of a stranger who died violently."),
        RawSeriesEpisode(providerKey: "e-osb-s01e02", name: "One Step Beyond - Season 1 Episode 2 - Night of April 14th", groupTitle: "Series | Mystery", logo: nil, streamURL: "https://example.com/series/osb/s01e02.mp4", plot: "Passengers booked on the Titanic are troubled by premonitions."),
        RawSeriesEpisode(providerKey: "e-ranger-s01e01", name: "The Lone Ranger (1949) S01E01 - Enter the Lone Ranger 720p", groupTitle: "Series | Western", logo: nil, streamURL: "https://example.com/series/ranger/s01e01.mp4", plot: "The sole survivor of an ambushed Texas Ranger patrol is nursed back to health by Tonto and takes up a masked identity."),
        RawSeriesEpisode(providerKey: "e-ranger-s01e02", name: "The Lone Ranger 1x02 - The Lone Ranger Fights On", groupTitle: "Series | Western", logo: nil, streamURL: "https://example.com/series/ranger/s01e02.mp4", plot: "The Ranger and Tonto track the outlaw Cavendish gang through the hills."),
        RawSeriesEpisode(providerKey: "e-ranger-s01e03", name: "The Lone Ranger - Season 1 Episode 3 - The Lone Ranger's Triumph", groupTitle: "Series | Western", logo: nil, streamURL: "https://example.com/series/ranger/s01e03.mp4", plot: "The hunt for Butch Cavendish reaches its end at Bryant's Gap."),
    ]

    // MARK: - EPG
    //
    // Anchored to `now` and generated forwards + backwards so that whenever the
    // app is opened there is always a programme "on now" on every listed channel,
    // and the guide has a full evening ahead.

    static func epg(now: Date) -> [RawEPGEvent] {
        let cal = Calendar(identifier: .gregorian)
        // Start each channel's grid on the hour, six hours before now.
        let topOfHour = cal.date(from: cal.dateComponents([.year, .month, .day, .hour], from: now)) ?? now
        let gridStart = cal.date(byAdding: .hour, value: -6, to: topOfHour) ?? now

        func slots(_ channelID: String, _ titles: [String]) -> [RawEPGEvent] {
            var events: [RawEPGEvent] = []
            var cursor = gridStart
            // Repeat the block so the grid runs ~18h forward from gridStart.
            for pass in 0..<3 {
                for (i, title) in titles.enumerated() {
                    let end = cal.date(byAdding: .minute, value: 60, to: cursor) ?? cursor
                    events.append(RawEPGEvent(
                        channelID: channelID, title: title,
                        subtitle: (i == 0 && pass == 1) ? "New episode" : nil,
                        description: "\(title) — \(channelID).",
                        start: cursor, stop: end, category: nil))
                    cursor = end
                }
            }
            return events
        }

        return
            slots("aurora1.se", ["Morgonstudion", "Nyheterna", "Kvällsmagasinet", "Granskarna", "Nyheter 21", "Dokumentären"]) +
            slots("aurora2.se", ["Vetenskapsmagasinet", "Nordiska deckare", "Bokprogrammet", "Sportsammandrag", "Doktorn svarar", "Kulturkvällen"]) +
            slots("nova.se", ["Frukost-tv", "Eftermiddag", "Nyheterna", "Testpanelen", "Gården", "Brottsfallen"]) +
            slots("kanalnorr.se", ["Family Hour", "The Flat Share", "Long Road North", "Kitchen Champions", "Alone in the Wild", "Restaurant Rescue"]) +
            slots("polar6.se", ["City Precinct", "Harbour Patrol", "Animated Hour", "Short Stories", "Comedy Club", "Weekend Movie"]) +
            slots("auroranyheter.se", ["Nyheter", "Ekonominytt", "Väder", "Nyheter", "Sport", "Nyheter"]) +
            slots("albion1.uk", ["Breakfast", "Antique Hunters", "News at One", "The Square", "Wild Planet", "Football Highlights"]) +
            slots("albionnews.uk", ["News", "Business Today", "Hard Questions", "The Context", "Evening Report", "The World Tonight"]) +
            slots("libertynews.us", ["Newsroom", "World Desk", "Global Interview", "Markets Today", "The Lead Story", "Prime Time"]) +
            slots("terra", ["Classic Car Rescue", "Air Investigation", "Ocean Deep", "Cosmos Explained", "Deep Sea Fishing", "Science Fails"]) +
            slots("odyssey", ["How Things Are Made", "Gold Hunters", "Arctic Fishermen", "Myth Testers", "Street Racers", "Lost Expeditions"]) +
            slots("arenasport1.se", ["Cycling: Stage 12", "Snooker", "Tennis Highlights", "Athletics", "Motorsport", "Cross-Country Skiing"]) +
            slots("arenapremium.se", ["Football: Matchday Live", "Ice Hockey Live", "Handball", "The Studio", "Golf", "Highlights"]) +
            slots("juniper.se", ["Morning Cartoons", "Puppet Theatre", "Adventure Island", "Animal Friends", "Story Time", "Kids News"]) +
            slots("fjord1.no", ["Dagsnytt", "Landet rundt", "Quiz Night", "Music Quiz", "Debatt", "Nattnytt"])
    }
}
