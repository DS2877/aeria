import Foundation
import Observation

/// Dependency container + top-level app state. Injected once at the root via
/// `.environment(...)` and read with `@Environment(AppEnvironment.self)`.
@MainActor
@Observable
public final class AppEnvironment {

    public enum LoadState: Equatable {
        case idle
        case loading
        case ready
        case failed(ProviderError)
    }

    // Dependencies
    public let database: CatalogDatabase
    public let repository: SQLiteCatalogRepository
    public let searchEngine: SearchEngine
    public let aiService: AIService
    public let watchProgress: WatchProgressStore
    public let channelHistory: ChannelHistoryStore
    public let favorites: FavoritesStore
    public let reminders = ReminderStore()
    public let providers: ProviderStore
    public let preferences: PreferencesStore
    public let parental: ParentalControlsStore
    public let metadata = MetadataService()
    public let network = NetworkMonitor()
    private let normalizer: Normalizer
    private var provider: (any ProviderClient)?
    private var refreshTask: Task<Void, Never>?

    /// How old each part of the cached catalogue can get before it's silently
    /// refreshed on launch. They change at very different rates, and the
    /// film/series lists are by far the biggest downloads.
    private static let refreshAfter: [(part: ImportParts, age: TimeInterval)] = [
        (.channels, 6 * 3600),
        (.guide, 12 * 3600),
        (.vod, 24 * 3600),
    ]

    /// The parts due for a background refresh — everything when the stored
    /// library was filtered under older market rules.
    private func dueParts() async -> ImportParts {
        let rules = (try? await database.metaValue(CatalogDatabase.MetaKey.relevanceRules)) ?? nil
        if rules != RelevanceFilter.rulesVersion { return .all }
        var due: ImportParts = []
        for (part, maxAge) in Self.refreshAfter {
            let age = await database.importedAt(part).map { Date().timeIntervalSince($0) } ?? .infinity
            if age > maxAge { due.insert(part) }
        }
        return due
    }

    /// True while a background library refresh is running (cache was shown first).
    public private(set) var isRefreshing = false

    // State
    public private(set) var loadState: LoadState = .idle
    public private(set) var vocabulary: SearchVocabulary = .init()
    /// Phases the current/most-recent import has reached — drives the
    /// "Preparing your library" checklist.
    public private(set) var reachedPhases: Set<ImportPhase> = []
    /// True once a catalog has loaded at least once this session.
    public private(set) var hasLoadedOnce = false
    /// False while the EPG (and, on a cold start, the full VOD set) is still
    /// loading in the background after the app became interactive.
    public private(set) var catalogComplete = false
    /// Bumps every time the background load finishes — views observe it to refresh.
    public private(set) var catalogRevision = 0 {
        didSet { if !channelsOnlyChange { vodRevision = catalogRevision } }
    }
    /// Follows `catalogRevision` except when only channels / the guide were
    /// refreshed — the Movies and Series grids watch this one, so a 6-hourly
    /// channel refresh doesn't reload them and lose your place.
    public private(set) var vodRevision = 0
    private var channelsOnlyChange = false
    /// Bumps as the background TMDB sweep lands batches of ratings/artwork.
    /// Only Home observes this (for the "Top Rated" row).
    public private(set) var metadataRevision = 0

    /// Set when a deep link (Top Shelf) needs a detail screen shown over the app.
    public var pendingRoute: AppRoute?

    /// TV or Movies & Series — `nil` shows the launch picker. Not restored at
    /// launch on purpose: the picker is the app's front door (focus waits on
    /// the mode used last, so it's one click).
    public private(set) var appMode: AppMode?

    private static let lastModeKey = "app.mode.v1"

    /// The mode used last — the picker's default focus.
    public var lastAppMode: AppMode {
        UserDefaults.standard.string(forKey: Self.lastModeKey).flatMap(AppMode.init(rawValue:)) ?? .vod
    }

    /// Open TV or Movies & Series.
    public func enter(_ mode: AppMode) {
        UserDefaults.standard.set(mode.rawValue, forKey: Self.lastModeKey)
        appMode = mode
        // A refresh waiting for a choice starts now — this mode's lists first.
        if let pending = deferredRefresh {
            deferredRefresh = nil
            startBackgroundRefresh(client: pending.client, providerID: pending.providerID,
                                   homeRegions: pending.homeRegions, parts: pending.parts)
        }
    }

    /// Back to the launch picker (Menu on Home).
    public func showModePicker() {
        appMode = nil
    }

    private static let launchModeKey = "app.launchMode.v1"

    /// What opens at launch: `nil` asks every time (the picker), otherwise
    /// straight into that mode. Settings → Start Up.
    public var launchMode: AppMode? {
        get { UserDefaults.standard.string(forKey: Self.launchModeKey).flatMap(AppMode.init(rawValue:)) }
        set {
            if let newValue { UserDefaults.standard.set(newValue.rawValue, forKey: Self.launchModeKey) }
            else { UserDefaults.standard.removeObject(forKey: Self.launchModeKey) }
            launchModeRevision &+= 1
        }
    }
    /// Lets Settings redraw when the start-up choice changes.
    public private(set) var launchModeRevision = 0

    private var topShelfWriteTask: Task<Void, Never>?

    public var activeProvider: ProviderDescriptor? {
        providers.activeConfiguration?.descriptor
    }

    /// True when there's no provider configured yet — the UI shows onboarding.
    public var needsProviderSetup: Bool { !providers.hasAnyProvider }

    public init() {
        self.database = CatalogDatabase.open()
        self.searchEngine = SearchEngine()
        self.repository = SQLiteCatalogRepository(database: self.database, searchEngine: self.searchEngine)
        self.aiService = AIService(mode: .onDeviceOnly)
        self.watchProgress = WatchProgressStore()
        self.channelHistory = ChannelHistoryStore()
        self.favorites = FavoritesStore()
        self.providers = ProviderStore()
        self.preferences = PreferencesStore()
        self.parental = ParentalControlsStore()
        self.normalizer = Normalizer()
        // Settings → Start Up: skip the picker and open the chosen mode.
        if let start = UserDefaults.standard.string(forKey: Self.launchModeKey).flatMap(AppMode.init(rawValue:)) {
            appMode = start
        }
        #if DEBUG
        if Self.isScreenshotRun {
            // Straight into the demo library on Home, past onboarding.
            providers.setActive(ProviderStore.demoID)
            preferences.completeOnboarding()
            // `-AeriaScreenshotSection guide` opens straight into a section
            // (the shell restores the last one); default Home. The section
            // picks the mode (guide / liveTV → TV, else Movies & Series);
            // `-AeriaMode tv|vod` sets it outright, `-AeriaModePicker` stops
            // on the launch picker.
            let args = ProcessInfo.processInfo.arguments
            let section: String? = args.firstIndex(of: "-AeriaScreenshotSection")
                .flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
            var mode: AppMode = (section == "guide" || section == "liveTV") ? .tv : .vod
            if let i = args.firstIndex(of: "-AeriaMode"), i + 1 < args.count,
               let explicit = AppMode(rawValue: args[i + 1]) { mode = explicit }
            for m in AppMode.allCases {
                UserDefaults.standard.removeObject(forKey: "sidebar.lastSection.v1.\(m.rawValue)")
            }
            if let section { UserDefaults.standard.set(section, forKey: "sidebar.lastSection.v1.\(mode.rawValue)") }
            if !args.contains("-AeriaModePicker") { enter(mode) }
        }
        #endif
    }

    #if DEBUG
    /// Launched by the CI screenshot test (`-AeriaScreenshots`).
    static var isScreenshotRun: Bool {
        ProcessInfo.processInfo.arguments.contains("-AeriaScreenshots")
    }

    /// Give the demo library some history and ratings so every Home row
    /// (Continue Watching, Top 10, Because You Watched) shows in screenshots.
    private func seedScreenshotState() async {
        let movies = await repository.newestMovies(limit: 12)
        for (i, movie) in movies.prefix(3).enumerated() {
            let duration = Double((movie.durationMinutes ?? 110) * 60)
            watchProgress.record(id: movie.id, kind: .movie,
                                 positionSeconds: duration * [0.35, 0.62, 0.18][i],
                                 durationSeconds: duration)
        }
        let series = await repository.newestSeries(limit: 8)
        var ratings: [CatalogID: Double] = [:]
        for (i, movie) in movies.enumerated() { ratings[movie.id] = 8.9 - Double(i) * 0.15 }
        for (i, show) in series.enumerated() { ratings[show.id] = 8.4 - Double(i) * 0.2 }
        await metadata.debugSeedRatings(ratings)
        metadataRevision += 1
        // A few watched and hearted channels, so the TV Home has its rows.
        let channels = await repository.channels(in: nil, sort: .number, page: 0, pageSize: 6)
        if channelHistory.recent(limit: 1).isEmpty {
            for channel in channels.prefix(3).reversed() { channelHistory.record(channel.id) }
        }
        for channel in channels.dropFirst(3).prefix(2) where !favorites.isFavorite(channel.id) {
            favorites.toggle(id: channel.id, kind: .liveChannel)
        }
    }
    #endif

    /// Keychain accounts for the optional API keys.
    static let aiKeyAccount = "anthropic.apiKey.v1"
    static let tmdbKeyAccount = "tmdb.apiKey.v1"

    /// Push the current preferences into the parts of the app that need them.
    /// Call after a load and whenever preferences change.
    ///
    /// `bumpRevision` nudges every feature screen to re-query — right after a
    /// user toggles a filter, yes; on the launch fast path, no (nothing changed
    /// and an extra `catalogRevision` bump there costs a full Home rebuild).
    public func applyPreferences(bumpRevision: Bool = true) async {
        let prefs = preferences.preferences
        await repository.setHideAdult(prefs.hideAdultContent)
        // Swedish market only — always on. (The import already drops foreign
        // rows; this also hides any left in a library imported under older
        // rules until its refresh lands.)
        await repository.setRegionLimit(true)
        await repository.setHomeRegions(RelevanceFilter.homeRegions(for: prefs.preferredAudioLanguages))
        await repository.setChannelRegionScope(prefs.channelRegionScope.swedishMarket)
        await repository.setRecentChannels(channelHistory.recent())
        await aiService.setMode(prefs.aiAssistedSearch ? .assisted : .onDeviceOnly)

        let aiKey = KeychainStore.get(Self.aiKeyAccount) ?? ""
        await aiService.setRemoteParser(aiKey.isEmpty ? nil : ClaudeQueryParser(apiKey: aiKey))
        await metadata.setKey(effectiveTMDBKey)

        // A toggle (adult / region) may have re-filtered the catalog — nudge the
        // feature screens to re-query.
        if bumpRevision, hasLoadedOnce { catalogRevision += 1 }
    }

    /// A key entered in Settings wins; otherwise the bundled default.
    private var effectiveTMDBKey: String {
        let custom = (KeychainStore.get(Self.tmdbKeyAccount) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? TMDBDefaults.readAccessToken : custom
    }

    public func setTMDBKey(_ key: String) async {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { KeychainStore.delete(Self.tmdbKeyAccount) }
        else { KeychainStore.set(trimmed, for: Self.tmdbKeyAccount) }
        await metadata.setKey(effectiveTMDBKey)
    }

    /// True when a *custom* key is set (the default always works regardless).
    public var hasTMDBKey: Bool {
        !(KeychainStore.get(Self.tmdbKeyAccount) ?? "").isEmpty
    }

    /// Store or clear the AI-assisted-search API key, then re-wire the parser.
    public func setAIKey(_ key: String) async {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            KeychainStore.delete(Self.aiKeyAccount)
        } else {
            KeychainStore.set(trimmed, for: Self.aiKeyAccount)
        }
        await applyPreferences()
    }

    public var hasAIKey: Bool {
        !(KeychainStore.get(Self.aiKeyAccount) ?? "").isEmpty
    }

    public static func live() -> AppEnvironment { AppEnvironment() }

    /// App launch. Only the TMDB key is wired before the catalog check — Home
    /// paints its cached snapshot on the very first frame and its cards ask
    /// TMDB for missing posters right away, so the key must already be set.
    /// Everything else in `applyPreferences` (AI key, recent channels, region
    /// rewrite) runs behind the first frame on the fast path, or before going
    /// interactive on a cold import — both inside `bootstrap`.
    public func startUp() async {
        await metadata.setKey(effectiveTMDBKey)
        await bootstrap()
        #if DEBUG
        if Self.isScreenshotRun { await seedScreenshotState() }
        #endif
    }

    /// The app came back to the foreground. An Apple TV keeps apps suspended
    /// for days, so whatever fell due meanwhile (the guide runs out after a
    /// day) is refreshed in the background, and screens showing "on now"
    /// redraw against the current time.
    public func didBecomeActive() async {
        guard case .ready = loadState, catalogComplete,
              let client = provider, let providerID = providers.activeConfiguration?.id else { return }
        let due = await dueParts()
        if !due.isEmpty {
            let homeRegions = RelevanceFilter.homeRegions(for: preferences.preferences.preferredAudioLanguages)
            startBackgroundRefresh(client: client, providerID: providerID, homeRegions: homeRegions, parts: due)
        } else if let left = lastActive, Date().timeIntervalSince(left) > 15 * 60 {
            // Nothing to fetch, but a quarter of an hour away: what's "on now"
            // has moved on — screens showing the time re-shape. (Not
            // `catalogRevision`: that would reload the film grids and lose
            // your place.)
            clockRevision += 1
        }
        lastActive = nil
    }

    /// The app went to the background (for `didBecomeActive`).
    public func didResignActive() {
        lastActive = Date()
        watchProgress.flush()
    }

    private var lastActive: Date?

    /// Bumped when time-based screens ("on now") should redraw without the
    /// library having changed.
    public private(set) var clockRevision = 0

    /// Load the active provider's catalog. If a completed import is already in
    /// the SQLite store, the app is interactive immediately and a stale copy is
    /// refreshed in the background. Otherwise the import is streamed in — the app
    /// goes interactive the moment the channel list lands, and movies / series /
    /// guide fill in behind it, none of it ever fully resident in memory.
    public func bootstrap(forceReload: Bool = false) async {
        if case .loading = loadState { return }
        if case .ready = loadState, !forceReload { return }

        guard let config = providers.activeConfiguration,
              let client = providers.makeClient(for: config) else {
            loadState = .idle
            return
        }
        provider = client
        let providerID = config.id
        let homeRegions = RelevanceFilter.homeRegions(for: preferences.preferences.preferredAudioLanguages)

        // Fast path: a completed import for this provider is already on disk.
        // Nothing here may block the first frame — flip the app ready, then do
        // the rest (vocabulary, Top Shelf, staleness check) in the background.
        if !forceReload, await database.isReady(providerID: providerID) {
            // Only the two scope flags gate what the first queries return, and
            // they're just in-memory booleans on the repository actor — set them
            // now, flip the app interactive, and run the rest of
            // `applyPreferences` (the region-priority rewrite, recent channels,
            // API keys) behind the first frame.
            await repository.setHideAdult(preferences.preferences.hideAdultContent)
            await repository.setRegionLimit(true)
            await repository.setHomeRegions(RelevanceFilter.homeRegions(for: preferences.preferences.preferredAudioLanguages))
            await repository.setChannelRegionScope(preferences.preferences.channelRegionScope.swedishMarket)
            loadState = .ready
            hasLoadedOnce = true
            catalogComplete = true
            reachedPhases = Set(ImportPhase.allCases)
            catalogRevision += 1
            AppLog.app.info("Catalog already on disk — ready without an import.")

            Task { [weak self] in
                guard let self else { return }
                await self.applyPreferences(bumpRevision: false)
                self.vocabulary = await self.repository.searchVocabulary()
                self.startMetadataWarmUp()
                await self.writeTopShelfSnapshot()

                // Refresh only what's due (channels 6 h, guide 12 h, films and
                // series 24 h) — or everything when the market rules changed.
                let due = await self.dueParts()
                guard !due.isEmpty else { return }
                if self.appMode == nil {
                    // On the picker: wait for the choice, so the lists for
                    // the mode you open are the ones fetched first.
                    self.deferredRefresh = (client, providerID, homeRegions, due)
                } else {
                    self.startBackgroundRefresh(client: client, providerID: providerID,
                                                homeRegions: homeRegions, parts: due)
                }
            }
            return
        }

        // Cold import — in passes, one slice of the library at a time, in the
        // order the mode you're in (or about to open) needs them. Each pass
        // is written and finished on its own, so what's landed is usable
        // while the rest downloads.
        reachedPhases = []
        catalogComplete = false
        loadState = .loading
        isColdImport = true
        defer { isColdImport = false; loadingUnit = nil; queuedUnits = [] }
        let reporter = ImportProgressReporter { [weak self] phase in
            Task { @MainActor in self?.markPhase(phase) }
        }
        var freshStore = !(await database.isReady(providerID: providerID))
        importedRawItems = 0
        var remaining = LoadUnit.allCases
        loadedUnits = []
        let partial = client.supportsPartialFetch
        do {
            let importStart = Date()
            while let unit = nextUnit(from: remaining) {
                // One slice per pass — or all of it at once for a provider
                // that can only send everything.
                let batch = partial ? [unit] : remaining
                remaining.removeAll { batch.contains($0) }
                loadingUnit = unit
                queuedUnits = Array(batch.dropFirst()) + remaining
                unitPhases = []
                unitStageLanded = false
                let writer = CatalogWriter(database: database, normalizer: normalizer,
                                           providerID: providerID, homeRegions: homeRegions)
                try await writer.begin(fresh: freshStore)
                freshStore = false
                let request = batch.reduce(ImportParts()) { $0.union($1.request) }
                try await client.fetchStaged(progress: reporter, parts: request) { [weak self] stage in
                    await self?.handleImportStage(stage, providerID: providerID, writer: writer)
                }
                guard providers.activeConfiguration?.id == providerID else { return }
                try await writer.finish()
                loadedUnits.formUnion(batch)
                loadingUnit = nil
                channelsOnlyChange = !batch.contains(.vod)
                catalogRevision += 1
                channelsOnlyChange = false
            }
            // Every part came in under today's rules.
            try? await database.setMeta(CatalogDatabase.MetaKey.relevanceRules, RelevanceFilter.rulesVersion)
            markPhase(.finalizing)

            // Only "the provider sent nothing at all" is an empty library —
            // not "everything was filtered out".
            if importedRawItems == 0 { throw ProviderError.emptyLibrary }

            catalogComplete = true
            if loadState != .ready {
                await applyPreferences()
                loadState = .ready
                hasLoadedOnce = true
            }
            vocabulary = await repository.searchVocabulary()

            let elapsed = String(format: "%.1f", Date().timeIntervalSince(importStart))
            AppLog.app.info("Catalog imported to SQLite in \(elapsed)s.")
            startMetadataWarmUp()
            await writeTopShelfSnapshot()
        } catch {
            if loadState == .ready, (error as? ProviderError) != .emptyLibrary {
                catalogComplete = true
                AppLog.provider.notice("Import failed after going interactive; keeping the partial catalog.")
            } else {
                let providerError = ProviderError.from(error)
                loadState = .failed(providerError)
                AppLog.provider.error("Bootstrap failed: \(String(describing: providerError))")
            }
        }
    }

    // MARK: - Loading in passes

    /// One slice of the library, fetched in its own pass.
    public enum LoadUnit: String, CaseIterable, Sendable, Hashable {
        /// The channel list, plus the quick now/next guide.
        case channels
        /// Films and series.
        case vod
        /// The full TV guide (XMLTV) — the biggest download.
        case guide

        var request: ImportParts {
            switch self {
            case .channels: return [.channels, .guidePreview]
            case .vod:      return .vod
            case .guide:    return .guide
            }
        }

        var part: ImportParts {
            switch self {
            case .channels: return .channels
            case .vod:      return .vod
            case .guide:    return .guide
            }
        }

        public var mode: AppMode { self == .vod ? .vod : .tv }
    }

    /// The pass running now, the ones still to come, and those done — the
    /// loading screens draw their progress from these.
    public private(set) var loadingUnit: LoadUnit?
    public private(set) var queuedUnits: [LoadUnit] = []
    public private(set) var loadedUnits: Set<LoadUnit> = []
    /// True during a first import (nothing on disk yet) — the only time the
    /// loading progress is shown; a background refresh stays out of sight.
    public private(set) var isColdImport = false
    /// Phases the running pass has reached, and whether its data has landed
    /// (and is being written).
    public private(set) var unitPhases: Set<ImportPhase> = []
    public private(set) var unitStageLanded = false
    /// Items the provider sent during this import, before any filtering.
    private var importedRawItems = 0
    /// A refresh that fell due on the picker, waiting for the choice.
    private var deferredRefresh: (client: any ProviderClient, providerID: String,
                                  homeRegions: Set<String>, parts: ImportParts)?

    /// The mode whose lists come first: the one you're in, else the one the
    /// app opens straight into.
    private var priorityMode: AppMode? { appMode ?? launchMode }

    /// Picked afresh before every pass, so choosing a mode mid-import puts
    /// its lists next.
    private func nextUnit(from remaining: [LoadUnit]) -> LoadUnit? {
        let order: [LoadUnit]
        switch priorityMode {
        case .tv:  order = [.channels, .guide, .vod]
        case .vod: order = [.vod, .channels, .guide]
        case nil:  order = [.channels, .vod, .guide]   // channels are quick; nobody waits long
        }
        return order.first { remaining.contains($0) }
    }

    /// How far the first import has come for one mode — `nil` once that
    /// mode has everything (or nothing is importing).
    public func loadProgress(for mode: AppMode) -> ModeLoadProgress? {
        guard isColdImport else { return nil }
        func state(_ unit: LoadUnit) -> (active: Bool, queued: Bool) {
            (loadingUnit == unit, queuedUnits.contains(unit))
        }
        let steps: [String]
        var current: Int
        switch mode {
        case .tv:
            steps = ["Connecting", "Channels", "What's on now", "Full TV guide"]
            let ch = state(.channels), guide = state(.guide)
            if ch.active {
                current = !unitPhases.contains(.channels) ? 0 : (unitStageLanded ? 2 : 1)
            } else if ch.queued {
                current = 0
            } else if guide.active || guide.queued {
                current = 3
            } else {
                return nil
            }
        case .vod:
            steps = ["Connecting", "Movies", "Series", "Organising"]
            let vod = state(.vod)
            if vod.active {
                if unitStageLanded { current = 3 }
                else if unitPhases.contains(.series) { current = 2 }
                else if unitPhases.contains(.movies) { current = 1 }
                else { current = 0 }
            } else if vod.queued {
                current = 0
            } else {
                return nil
            }
        }
        // Our lists are queued behind the other mode's pass.
        let waitingOn: AppMode? = {
            guard let running = loadingUnit, running.mode != mode else { return nil }
            return running.mode
        }()
        return ModeLoadProgress(mode: mode, steps: steps, current: current, waitingOn: waitingOn)
    }

    /// Normalise + write one staged slice, then flip the app interactive on the
    /// first content stage and nudge the feature screens to re-query. `@MainActor`
    /// so it can touch published state; the heavy work is on the writer actor.
    private func handleImportStage(_ stage: RawStage, providerID: String, writer: CatalogWriter) async {
        guard providers.activeConfiguration?.id == providerID else { return }
        if let unit = loadingUnit, stage.part == unit.part { unitStageLanded = true }
        switch stage {
        case .channels(let raw): importedRawItems += raw.count
        case .vod(let movies, let shells, let episodes): importedRawItems += movies.count + shells.count + episodes.count
        case .guide, .guidePreview: break
        }
        do { try await writer.ingest(stage) }
        catch { AppLog.provider.error("Import stage failed: \(String(describing: error))") }

        switch stage {
        case .channels, .vod:
            if loadState != .ready {
                await applyPreferences()
                loadState = .ready
                hasLoadedOnce = true
            }
        case .guide, .guidePreview:
            break
        }
        catalogRevision += 1
    }

    /// Manually re-pull the active provider's library (Settings → Refresh).
    public func refreshLibrary() async {
        guard let client = provider, let providerID = providers.activeConfiguration?.id else { return }
        let homeRegions = RelevanceFilter.homeRegions(for: preferences.preferences.preferredAudioLanguages)
        startBackgroundRefresh(client: client, providerID: providerID, homeRegions: homeRegions)
        await refreshTask?.value
    }

    /// Re-import in the background, updating rows in place so nothing on screen
    /// goes blank while it runs.
    private func startBackgroundRefresh(client: any ProviderClient, providerID: String,
                                        homeRegions: Set<String>, parts: ImportParts = .all) {
        guard refreshTask == nil else { return }
        isRefreshing = true
        refreshTask = Task { [weak self] in
            guard let self else { return }
            defer { self.refreshTask = nil; self.isRefreshing = false }
            // A pass per due slice, the open mode's first; each lands on
            // screen as soon as it's written.
            var remaining = LoadUnit.allCases.filter { parts.contains($0.part) }
            var refreshed: ImportParts = []
            let partial = client.supportsPartialFetch
            while let unit = self.nextUnit(from: remaining) {
                let batch = partial ? [unit] : remaining
                remaining.removeAll { batch.contains($0) }
                let writer = CatalogWriter(database: self.database, normalizer: self.normalizer,
                                           providerID: providerID, homeRegions: homeRegions)
                do {
                    try await writer.begin(fresh: false)
                    let request = batch.reduce(ImportParts()) { $0.union($1.request) }
                    try await client.fetchStaged(progress: .ignore, parts: request) { stage in
                        try? await writer.ingest(stage)
                    }
                    guard !Task.isCancelled,
                          self.providers.activeConfiguration?.id == providerID else { return }
                    try await writer.finish()
                    for done in batch { refreshed.insert(done.part) }
                    await self.applyPreferences(bumpRevision: false)
                    self.channelsOnlyChange = !batch.contains(.vod)
                    self.catalogRevision += 1
                    self.channelsOnlyChange = false
                } catch {
                    AppLog.provider.notice("Background refresh of \(unit.rawValue, privacy: .public) failed; keeping the existing copy.")
                }
            }
            if refreshed == .all {
                try? await self.database.setMeta(CatalogDatabase.MetaKey.relevanceRules, RelevanceFilter.rulesVersion)
            }
            self.vocabulary = await self.repository.searchVocabulary()
            AppLog.app.info("Catalog refreshed in the background (parts \(refreshed.rawValue, privacy: .public)).")
        }
    }

    /// Kick off a background TMDB sweep so posters and ratings fill in without
    /// the user having to scroll. Rate-limited inside `MetadataService`.
    private func startMetadataWarmUp() {
        Task { [weak self] in
            guard let self else { return }
            guard await self.metadata.isEnabled else { return }
            let seeds = await self.repository.artworkSeeds(movieLimit: 600, seriesLimit: 250)
            await self.metadata.warmUp(seeds) {
                Task { @MainActor [weak self] in self?.metadataRevision += 1 }
            }
        }
    }

    private func markPhase(_ phase: ImportPhase) {
        // Passes run in whichever order the chosen mode needs, so a phase
        // implies nothing about the others — except that we're connected.
        reachedPhases.insert(.connecting)
        reachedPhases.insert(phase)
        unitPhases.insert(phase)
    }

    /// Make `config` active and load its catalog. The store keeps one provider's
    /// catalog at a time; switching triggers a fresh import (which wipes first).
    public func activate(_ config: ProviderConfiguration) async {
        refreshTask?.cancel()
        refreshTask = nil
        await metadata.cancelWarmUp()
        HomeSnapshotStore.clear()   // the cached screen belongs to the old library
        providers.setActive(config.id)
        loadState = .idle
        hasLoadedOnce = false
        catalogComplete = false
        reachedPhases = []
        await bootstrap(forceReload: false)
    }

    /// Remove a provider; wipe the catalog store if it was the loaded one.
    public func removeProvider(_ id: String) async {
        let wasLoaded = await database.loadedProviderID() == id
        providers.remove(id)
        if wasLoaded || !providers.hasAnyProvider {
            HomeSnapshotStore.clear()
            try? await database.clearCatalog()
            try? await database.setMeta(CatalogDatabase.MetaKey.providerID, nil)
            try? await database.setMeta(CatalogDatabase.MetaKey.importComplete, "0")
        }
        if !providers.hasAnyProvider {
            loadState = .idle
            hasLoadedOnce = false
        }
    }

    /// Load episodes for a series that was imported as a shell (Xtream).
    public func ensureEpisodes(forSeries id: CatalogID) async -> Series? {
        // One provider request per series, however many callers (focus warm-up
        // and the detail page opening) ask at once.
        if let running = episodeLoads[id] { return await running.value }
        let task = Task<Series?, Never> { @MainActor [weak self] in
            await self?.loadEpisodes(forSeries: id)
        }
        episodeLoads[id] = task
        let result = await task.value
        episodeLoads[id] = nil
        return result
    }

    private var episodeLoads: [CatalogID: Task<Series?, Never>] = [:]
    private var detailLoads: [CatalogID: Task<Bool, Never>] = [:]
    /// Titles whose details were already asked for this session.
    private var detailsTried: Set<CatalogID> = []

    /// Big providers leave the description, cast and backdrop out of their
    /// film / series lists; fetch them for one title (once per session) and
    /// store them. Returns true when something new was stored.
    @discardableResult
    public func ensureDetails(movie: Movie) async -> Bool {
        guard (movie.synopsis ?? "").isEmpty else { return false }
        return await loadDetails(id: movie.id, request: .movie(streamURL: movie.streamURL), series: false)
    }

    @discardableResult
    public func ensureDetails(series: Series) async -> Bool {
        guard (series.synopsis ?? "").isEmpty, let key = series.providerSeriesKey else { return false }
        return await loadDetails(id: series.id, request: .series(key: key), series: true)
    }

    private func loadDetails(id: CatalogID, request: DetailsRequest, series: Bool) async -> Bool {
        if let running = detailLoads[id] { return await running.value }
        guard !detailsTried.contains(id), let client = provider else { return false }
        detailsTried.insert(id)
        let repository = self.repository
        let task = Task<Bool, Never> {
            guard let details = try? await client.fetchDetails(request) else { return false }
            if series { await repository.fillDetails(details, forSeries: id) }
            else { await repository.fillDetails(details, forMovie: id) }
            return details.plot != nil || details.backdropURL != nil || !details.cast.isEmpty
        }
        detailLoads[id] = task
        let stored = await task.value
        detailLoads[id] = nil
        return stored
    }

    /// What "For You" ranks Movies and Series by: your audio languages, then
    /// your subtitle language (Swedish when nothing is set), and the three
    /// genres you watch and heart most.
    public func forYouProfile() async -> ForYouProfile {
        let prefs = preferences.preferences
        var languages = prefs.preferredAudioLanguages
        if let sub = prefs.preferredSubtitleLanguage, !languages.contains(sub) { languages.append(sub) }
        if languages.isEmpty, let swedish = Language(code: "sv") { languages = [swedish] }

        let watched = watchProgress.history(limit: 80)
        let favs = favorites.all()
        let movieIDs = Array(Set(watched.filter { $0.kind == .movie }.map(\.itemID)
                                 + favs.filter { $0.kind == .movie }.map(\.itemID)))
        // Series progress is stored per episode: map each back to its show.
        let watchedShows = await repository.seriesIDs(
            forEpisodes: watched.prefix(60).filter { $0.kind == .series }.map(\.itemID))
        let seriesIDs = Array(Set(watchedShows + favs.filter { $0.kind == .series }.map(\.itemID)))
        var counts: [Genre: Int] = [:]
        if !movieIDs.isEmpty {
            for m in await repository.movies(ids: movieIDs) {
                for g in m.genres where g != .other { counts[g, default: 0] += 1 }
            }
        }
        if !seriesIDs.isEmpty {
            for s in await repository.series(ids: Array(seriesIDs.prefix(40))) {
                for g in s.genres where g != .other { counts[g, default: 0] += 2 }   // a series is many evenings
            }
        }
        let genres = counts
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }
            .prefix(3).map(\.key)
        return ForYouProfile(languages: languages, genres: Array(genres))
    }
    private var warmTask: Task<Void, Never>?

    /// A card has had focus for a moment: get its detail page ready before the
    /// click — episodes from the provider (series), TMDB details and the
    /// backdrop image — so the page opens complete instead of filling in.
    /// Only the latest focused card is warmed; moving on cancels the wait.
    public func warmUp(_ route: AppRoute) {
        warmTask?.cancel()
        warmTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard let self, !Task.isCancelled else { return }
            switch route {
            case .series(let id):
                guard let series = await self.repository.series(id: id) else { return }
                if let url = series.backdropURL ?? series.posterURL { ImageCache.shared.prefetch([url], size: .backdrop) }
                guard !Task.isCancelled else { return }
                if !series.hasEpisodes { _ = await self.ensureEpisodes(forSeries: id) }
                await self.ensureDetails(series: series)
                let meta = await self.metadata.details(for: id, title: series.title,
                                                       year: series.year, isSeries: true)
                if series.backdropURL == nil, let url = meta?.backdropURL { ImageCache.shared.prefetch([url], size: .backdrop) }
            case .movie(let id):
                guard let movie = await self.repository.movie(id: id) else { return }
                if let url = movie.backdropURL ?? movie.posterURL { ImageCache.shared.prefetch([url], size: .backdrop) }
                guard !Task.isCancelled else { return }
                await self.ensureDetails(movie: movie)
                let meta = await self.metadata.details(for: id, title: movie.title,
                                                       year: movie.year, isSeries: false)
                if movie.backdropURL == nil, let url = meta?.backdropURL { ImageCache.shared.prefetch([url], size: .backdrop) }
            default:
                return
            }
        }
    }

    private func loadEpisodes(forSeries id: CatalogID) async -> Series? {
        guard var series = await repository.series(id: id) else { return nil }
        if series.hasEpisodes { return series }
        guard let key = series.providerSeriesKey, let client = provider,
              let providerID = providers.activeConfiguration?.id else { return series }
        do {
            let rawEpisodes = try await client.fetchEpisodes(seriesKey: key)
            let normalizer = self.normalizer
            let seasons = await Task.detached(priority: .userInitiated) {
                normalizer.seasons(forEpisodes: rawEpisodes, seriesID: id, providerID: providerID)
            }.value
            await repository.attachSeasons(seasons, toSeriesID: id)
            series.seasons = seasons
            return series
        } catch {
            AppLog.provider.error("Episode load failed: \(String(describing: ProviderError.from(error)))")
            return series
        }
    }

    public func setAIMode(_ mode: AIService.Mode) async {
        await aiService.setMode(mode)
    }

    // MARK: - Playback

    /// Build a `PlaybackItem` for a movie, applying any saved resume position.
    /// `fromStart` ignores the resume point so the viewer can restart the film.
    public func playback(forMovie id: CatalogID, fromStart: Bool = false) async -> PlaybackItem? {
        guard let movie = await repository.movie(id: id) else { return nil }
        let resume = fromStart ? nil : watchProgress.progress(for: id)
        return PlaybackItem(
            id: movie.id,
            kind: .movie,
            url: movie.streamURL,
            title: movie.title,
            subtitle: [movie.year.map(String.init), movie.genres.first?.displayName]
                .compactMap { $0 }.joined(separator: " · "),
            isLive: false,
            resumeAt: resume?.isResumable == true ? resume?.positionSeconds : nil,
            durationSeconds: movie.durationMinutes.map { Double($0 * 60) },
            synopsis: movie.synopsis,
            artworkURL: movie.posterURL ?? movie.backdropURL
        )
    }

    public func playback(forEpisode episode: Episode, seriesTitle: String) -> PlaybackItem {
        let resume = watchProgress.progress(for: episode.id)
        return PlaybackItem(
            id: episode.id,
            kind: .series,
            url: episode.streamURL,
            title: seriesTitle,
            subtitle: "\(episode.code) · \(episode.title)",
            isLive: false,
            resumeAt: resume?.isResumable == true ? resume?.positionSeconds : nil,
            durationSeconds: episode.durationMinutes.map { Double($0 * 60) },
            synopsis: episode.overview,
            artworkURL: episode.stillURL
        )
    }

    /// The episode after `finished`, ready to play — or `nil` when it isn't an
    /// episode, it was the last one, or the viewer turned autoplay off. Feeds
    /// the player's in-place "Up Next" countdown.
    public func nextEpisodePlayback(after finished: PlaybackItem) async -> PlaybackItem? {
        guard finished.kind == .series, !finished.isLive,
              preferences.preferences.autoPlayNextEpisode,
              let episode = await repository.episode(id: finished.id),
              let series = await ensureEpisodes(forSeries: episode.seriesID)
        else { return nil }
        let ordered = series.seasons
            .sorted { $0.number < $1.number }
            .flatMap { $0.episodes.sorted { $0.episodeNumber < $1.episodeNumber } }
        guard let index = ordered.firstIndex(where: { $0.id == episode.id }),
              index + 1 < ordered.count else { return nil }
        return playback(forEpisode: ordered[index + 1], seriesTitle: series.title)
    }

    /// `recordView: false` for previews (the Guide's mini player) — a glance
    /// shouldn't count as watching, nor reshuffle "your regulars first" while
    /// the viewer is still browsing.
    public func playback(forChannel id: CatalogID, recordView: Bool = true) async -> PlaybackItem? {
        guard let channel = await repository.channel(id: id) else { return nil }
        if recordView { recordChannelView(channel.id) }
        return PlaybackItem(
            id: channel.id,
            kind: .liveChannel,
            url: channel.streamURL,
            title: channel.name,
            subtitle: channel.category,
            isLive: true,
            artworkURL: channel.logoURL
        )
    }

    public func recordProgress(id: CatalogID, kind: ContentKind, position: Double, duration: Double) {
        watchProgress.record(id: id, kind: kind, positionSeconds: position, durationSeconds: duration)
        scheduleTopShelfWrite()
    }

    /// Called when live playback of a channel starts — feeds the "your regulars
    /// first" ordering in Live TV and the Home "Live Now" row.
    public func recordChannelView(_ id: CatalogID) {
        channelHistory.record(id)
        Task {
            await repository.setRecentChannels(channelHistory.recent())
            // Not `catalogRevision`: that reloads every list — Live TV would
            // reshuffle under you as you come back from the channel, and the
            // film grids would lose their place. Only the TV Home listens.
            channelHistoryRevision += 1
        }
    }

    /// History → Clear: everywhere that ranks "your regulars" forgets them.
    public func clearChannelHistory() {
        channelHistory.clear()
        Task {
            await repository.setRecentChannels([])
            channelHistoryRevision += 1
        }
    }

    /// Bumped when a channel is watched (the TV Home's Recently Watched).
    public private(set) var channelHistoryRevision = 0

    /// "Mark as Watched" from a Continue Watching card — records a finished entry
    /// so the item drops out (a series advances to its next episode).
    public func markWatched(id: CatalogID, kind: ContentKind) {
        let duration = watchProgress.progress(for: id)?.durationSeconds ?? 1
        watchProgress.record(id: id, kind: kind, positionSeconds: duration, durationSeconds: duration)
        Task { await writeTopShelfSnapshot() }
    }

    /// "Remove" from a Continue Watching card.
    public func removeFromContinueWatching(id: CatalogID) {
        watchProgress.clear(id: id)
        Task { await writeTopShelfSnapshot() }
    }

    /// Clear an item's resume point / watched flag entirely.
    public func markUnwatched(id: CatalogID) {
        watchProgress.clear(id: id)
        Task { await writeTopShelfSnapshot() }
    }

    /// Mark a batch of episodes finished in one go (a whole season). Records
    /// them all, then writes the Top Shelf hand-off once.
    public func markEpisodesWatched(_ ids: [CatalogID]) {
        guard !ids.isEmpty else { return }
        for id in ids {
            let duration = watchProgress.progress(for: id)?.durationSeconds ?? 1
            watchProgress.record(id: id, kind: .series, positionSeconds: duration, durationSeconds: duration)
        }
        Task { await writeTopShelfSnapshot() }
    }

    /// Clear the resume point / watched flag for a batch of episodes at once.
    public func markEpisodesUnwatched(_ ids: [CatalogID]) {
        guard !ids.isEmpty else { return }
        ids.forEach { watchProgress.clear(id: $0) }
        Task { await writeTopShelfSnapshot() }
    }

    // MARK: - Deep links (Top Shelf)

    /// Handle an `aeria://…` URL opened from the Top Shelf. Shown as a cover over
    /// whatever screen is active.
    public func open(_ url: URL) {
        guard let route = AppRoute(deepLink: url) else {
            AppLog.app.notice("Ignored unrecognised deep link.")
            return
        }
        pendingRoute = route
    }

    public func clearPendingRoute() { pendingRoute = nil }

    // MARK: - Top Shelf snapshot

    /// Coalesced write of the Top Shelf hand-off (Continue Watching + Recently
    /// Added) to the shared App Group container.
    func scheduleTopShelfWrite() {
        topShelfWriteTask?.cancel()
        topShelfWriteTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            await self?.writeTopShelfSnapshot()
        }
    }

    func writeTopShelfSnapshot() async {
        guard await repository.isReady() else { return }
        let progress = watchProgress.allEntries()

        let resume = await repository.resumePoints(progress: progress, limit: 12)
        var continueItems: [TopShelfPayload.Item] = []
        for point in resume {
            var image = point.artworkURL
            if image == nil {
                image = await metadata.metadata(for: point.containerID, title: point.primaryTitle,
                                                year: nil, isSeries: point.isSeries)?.posterURL
            }
            continueItems.append(.init(
                title: point.primaryTitle, subtitle: point.secondaryText, imageURL: image,
                routeKind: point.isSeries ? "series" : "movie", id: point.containerID.rawValue
            ))
        }

        let recentMovies = await repository.newestMovies(limit: 8)
        let recentSeries = await repository.newestSeries(limit: 4)
        var recentItems: [TopShelfPayload.Item] = []
        for movie in recentMovies {
            var image = movie.posterURL
            if image == nil {
                image = await metadata.metadata(for: movie.id, title: movie.title,
                                                year: movie.year, isSeries: false)?.posterURL
            }
            recentItems.append(.init(title: movie.title, subtitle: movie.year.map(String.init),
                                     imageURL: image, routeKind: "movie", id: movie.id.rawValue))
        }
        for series in recentSeries {
            var image = series.posterURL
            if image == nil {
                image = await metadata.metadata(for: series.id, title: series.title,
                                                year: series.year, isSeries: true)?.posterURL
            }
            recentItems.append(.init(title: series.title, subtitle: series.year.map(String.init),
                                     imageURL: image, routeKind: "series", id: series.id.rawValue))
        }

        let payload = TopShelfPayload(continueWatching: continueItems, recentlyAdded: recentItems)
        await Task.detached { TopShelfStore.save(payload) }.value
    }
}


/// How far the first import has come for one mode: its steps, the one
/// running, and whether it's queued behind the other mode's pass.
public struct ModeLoadProgress: Equatable, Sendable {
    public let mode: AppMode
    public let steps: [String]
    /// Index into `steps` of the step running now.
    public let current: Int
    /// Set while the other mode's lists are downloading and ours wait.
    public let waitingOn: AppMode?

    /// Steps done, as a fraction of all.
    public var fraction: Double { Double(current) / Double(max(steps.count, 1)) }
}
