import SwiftUI

/// The app's main navigation — a left rail that sits **collapsed to icons while
/// you're in the content** and expands with labels, over the content, the moment
/// focus returns to it (the Apple TV app pattern). The selected section's screen
/// fills the rest; screens you've visited stay mounted behind the current one,
/// so switching sections is instant and keeps scroll position and focus.
///
/// Non-blocking: if the library is still importing, a slim status pill appears
/// over the content instead of locking the user out.
struct SidebarShell: View {
    @Environment(AppEnvironment.self) private var env

    /// TV or Movies & Series — each shell shows only its own sections.
    let mode: AppMode

    enum Section: String, CaseIterable, Identifiable {
        case home, search, liveTV, guide, movies, series, favorites, history, settings
        /// The rail button that switches to the other mode (not a screen).
        case switchMode
        var id: String { rawValue }

        var title: String {
            switch self {
            case .home: return "Home"
            case .search: return "Search"
            case .liveTV: return "Live TV"
            case .guide: return "Guide"
            case .movies: return "Movies"
            case .series: return "Series"
            case .favorites: return "Favorites"
            case .history: return "History"
            case .settings: return "Settings"
            case .switchMode: return "Switch"
            }
        }
        var icon: String {
            switch self {
            case .home: return "house.fill"
            case .search: return "magnifyingglass"
            case .liveTV: return "tv.fill"
            case .guide: return "rectangle.grid.1x2.fill"
            case .movies: return "film.fill"
            case .series: return "rectangle.stack.fill"
            case .favorites: return "heart.fill"
            case .history: return "clock.arrow.circlepath"
            case .settings: return "gearshape.fill"
            case .switchMode: return "arrow.left.arrow.right"
            }
        }
    }

    /// Search sits *above* Home: the app opens on Home, ↑ reaches Search, ↓
    /// walks the sections — Search's keyboard no longer sits in the way of
    /// moving down the rail.
    private static func primary(for mode: AppMode) -> [Section] {
        switch mode {
        case .tv:  return [.search, .home, .liveTV, .guide, .favorites, .history]
        case .vod: return [.search, .home, .movies, .series, .favorites, .history]
        }
    }
    private var primary: [Section] { Self.primary(for: mode) }

    /// Rail widths. The content keeps a permanent `collapsed`-wide gutter; when
    /// the rail expands it draws over the gutter *and* the content scales back
    /// out of its way (the Apple TV app move) so nothing is ever hidden.
    private static let collapsed: CGFloat = 108
    private static let expanded: CGFloat = 292

    /// How far the content is pushed + how much it shrinks while the rail is
    /// open. Tuned so the content's leading edge clears the expanded rail.
    private static let contentInsetShift: CGFloat = expanded - collapsed
    private static let railAnimation: Animation = .easeOut(duration: 0.26)

    /// Restored synchronously at init so the first frame already shows the
    /// right screen — setting it later (`.onAppear`) would flash Home first.
    @State private var selection: Section
    @FocusState private var focusedItem: Section?
    /// Sections the user has opened at least once — kept mounted from then on.
    @State private var visited: Set<Section>
    /// Section view models outlive the view tree — and the mode switch (the
    /// root owns them) — so revisiting a screen shows what it already had.
    @Environment(SectionModels.self) private var models
    /// The content area's focus scope — clicking a rail item moves focus into
    /// it with `resetFocus`, rather than releasing focus and letting the
    /// focus engine pick (it picked the rail's top item, Home).
    @Namespace private var contentScope
    /// Bumped when a sidebar item is clicked; the visible section answers by
    /// focusing its entry element (`sectionEntryFocus`).
    @State private var diveToken = 0
    /// Home is showing the full loading panel — the corner pill would repeat it.
    @State private var fullLoadingShown = false
    /// A programme reminder that's starting now, and the channel it opened.
    @State private var dueReminder: Reminder?
    @State private var reminderChannel: CatalogID?
    @State private var shownSince: Date?

    private var lastSectionKey: String { Self.lastSectionKey(mode) }
    private static func lastSectionKey(_ mode: AppMode) -> String { "sidebar.lastSection.v1.\(mode.rawValue)" }

    init(mode: AppMode) {
        self.mode = mode
        // Settings is a place you visit, not one you live in — relaunching into
        // it feels like a glitch, so it falls back to Home. So does anything
        // that isn't part of this mode.
        let saved = UserDefaults.standard.string(forKey: Self.lastSectionKey(mode))
            .flatMap(Section.init(rawValue:))
        let restored: Section
        if let saved, saved != .settings, Self.primary(for: mode).contains(saved) { restored = saved }
        else { restored = .home }
        _selection = State(initialValue: restored)
        _visited = State(initialValue: [restored])
    }

    /// The rail is expanded whenever it owns focus.
    private var railExpanded: Bool { focusedItem != nil }

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: Self.collapsed)   // permanent gutter
            content
                .focusScope(contentScope)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .top) {
                    VStack(spacing: Metrics.space1) {
                        if !env.network.isOnline { OfflinePill() }
                        LibraryStatusPill()
                    }
                    .animation(.easeInOut, value: env.network.isOnline)
                }
                // First import: this mode's lists still coming in — a small
                // progress pill in the corner (Home shows the full panel when
                // it has nothing yet).
                .onPreferenceChange(FullLoadingShownKey.self) { fullLoadingShown = $0 }
                .overlay(alignment: .bottomTrailing) {
                    if let progress = env.loadProgress(for: mode), !(fullLoadingShown && selection == .home) {
                        ModeLoadingPill(progress: progress)
                            .padding(.trailing, Metrics.screenMargin)
                            .padding(.bottom, Metrics.space4)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.easeInOut(duration: 0.35), value: env.loadProgress(for: mode))
                // While the rail is open: nudge the content right and shrink it
                // toward its trailing edge so its leading edge clears the rail,
                // and dim it so the menu clearly has focus.
                .offset(x: railExpanded ? Self.contentInsetShift * 0.32 : 0)
                .scaleEffect(railExpanded ? 0.92 : 1, anchor: .trailing)
                .overlay {
                    Rectangle().fill(.black)
                        // While Home only shows its loading panel there's nothing to
                        // focus but the menu — don't dim the progress with it.
                        .opacity(railExpanded && !(fullLoadingShown && selection == .home) ? 0.42 : 0)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }
                .animation(Self.railAnimation, value: railExpanded)
                // Its own focus region — pressing → from anywhere in the rail
                // lands on the content's last-focused element (the tvOS
                // two-column pattern).
                .focusSection()
                // Menu on a section's *root* screen moves focus back to the
                // rail (the Apple TV convention). Each section applies
                // `.menuReturnsToSidebar()` to its root view, inside its
                // NavigationStack — so on a pushed detail screen Menu pops back
                // one step first. (Attached here, around the whole stack, it
                // swallowed Menu on detail screens too.) Home does the same:
                // Menu → the rail → the TV / Movies picker → out of the app.
                .environment(\.contentFocusScope, contentScope)
                .environment(\.sectionDiveToken, diveToken)
                .environment(\.returnToSidebar, {
                    withAnimation(Self.railAnimation) { focusedItem = selection }
                })
                .environment(\.appMode, mode)
        }
        .background(Palette.canvas.ignoresSafeArea())
        .overlay(alignment: .leading) { rail }
        // A reminder starting: a banner in the top corner; Play/Pause watches it.
        .overlay(alignment: .topTrailing) {
            if let reminder = dueReminder {
                ReminderBanner(reminder: reminder)
                    .padding(.top, Metrics.space2)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.45), value: dueReminder)
        .onPlayPauseCommand {
            guard let reminder = dueReminder else { return }
            env.reminders.finish(reminder)
            dueReminder = nil
            reminderChannel = CatalogID(rawValue: reminder.channelID)
        }
        .liveChannelPlayer($reminderChannel)
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-AeriaReminderPreview") {
                try? await Task.sleep(for: .seconds(2))
                shownSince = Date().addingTimeInterval(3600)   // stays up for the screenshot
                dueReminder = Reminder(id: "preview", channelID: "preview", channelName: "Arena Sport 1",
                                       title: "Ice Hockey Live", start: Date().addingTimeInterval(30))
            }
            if ProcessInfo.processInfo.arguments.contains("-AeriaReminderInPlayer") {
                env.reminders.toggle(channelID: CatalogID(rawValue: "preview"), channelName: "Arena Sport Premium",
                                     title: "Ice Hockey Live", start: Date().addingTimeInterval(50))
            }
            #endif
            while !Task.isCancelled {
                if dueReminder != nil, env.reminders.playerActive {
                    // A player came up: it shows the reminder itself.
                    dueReminder = nil
                } else if let shown = dueReminder {
                    // Up for a minute and a half, then it's dealt with.
                    if let since = shownSince, Date().timeIntervalSince(since) > 90 {
                        env.reminders.finish(shown)
                        dueReminder = nil
                    }
                } else if !env.reminders.playerActive, let next = env.reminders.due(at: Date()) {
                    shownSince = Date()
                    dueReminder = next
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .onChange(of: env.activeProvider?.id) { _, _ in
            // A different library — nothing the old models hold is valid.
            models.reset()
            visited = [selection]
        }
        .task {
            // Entering a mode on Home lands focus on its banner, not on a
            // dimmed screen behind the menu. (Another restored section opens
            // with focus on its rail item, as before.)
            guard selection == .home else { return }
            try? await Task.sleep(for: .milliseconds(350))
            diveToken &+= 1
        }
        .onChange(of: focusedItem) { old, item in
            // The switch button isn't a screen — hovering it changes nothing.
            if item == .switchMode { return }
            // Backstop for the default-focus rule above: arriving in the rail
            // from the content on any item but the current section snaps to
            // the current section instead of switching screens.
            if old == nil, let item, item != selection {
                focusedItem = selection
                return
            }
            // Focus-driven, the way the Apple TV app works: moving up/down the
            // rail switches the content live. Cheap now that panels stay mounted.
            if let item {
                selection = item
                visited.insert(item)
            }
        }
        .onChange(of: selection) { _, section in
            UserDefaults.standard.set(section.rawValue, forKey: lastSectionKey)
        }
        .onChange(of: env.pendingRoute) { _, route in
            // A Top Shelf deep link lands here — Home owns the nav stack that
            // shows detail screens.
            if route != nil {
                // Home shows it; focus goes into the content (not the rail,
                // which would expand and dim the page that's opening).
                selection = .home
                visited.insert(.home)
                diveToken &+= 1
            }
        }
    }

    // MARK: Rail

    private var rail: some View {
        VStack(alignment: .leading, spacing: Metrics.space1) {
            railHeader
                .padding(.top, Metrics.space4)
                .padding(.bottom, Metrics.space3)

            ForEach(primary) { item in
                SidebarItem(section: item, isSelected: selection == item, expanded: railExpanded) {
                    select(item)
                }
                .focused($focusedItem, equals: item)
            }

            Spacer(minLength: 0)

            // Switch to the other mode — TV Channels ⇄ Movies & Series.
            SidebarItem(section: .switchMode, isSelected: false, expanded: railExpanded,
                        titleOverride: mode.other.title, iconOverride: mode.other.symbol) {
                select(.switchMode)
            }
            .focused($focusedItem, equals: .switchMode)

            SidebarItem(section: .settings, isSelected: selection == .settings, expanded: railExpanded) {
                select(.settings)
            }
            .focused($focusedItem, equals: .settings)
            .padding(.bottom, Metrics.space4)
        }
        .frame(width: railExpanded ? Self.expanded : Self.collapsed, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(railBackground)
        .shadow(color: .black.opacity(railExpanded ? 0.6 : 0), radius: 44, x: 14)
        .animation(Self.railAnimation, value: railExpanded)
        .focusSection()
        // Menu in the rail on any section but Home goes Home first (the Apple
        // TV app's behaviour); Menu on Home goes back to the TV / Movies
        // picker, and Menu there leaves the app.
        .onExitCommand {
            if selection != .home {
                withAnimation(Self.railAnimation) {
                    selection = .home
                    visited.insert(.home)
                    focusedItem = .home
                }
            } else {
                env.showModePicker()
            }
        }
        // Entering the rail always lands on the section you're *in* — not on
        // whichever item happens to sit level with the focused card (tvOS's
        // geometric default). `.userInitiated` makes this apply on every
        // ← into the rail, not just the first focus pass.
        .defaultFocus($focusedItem, selection, priority: .userInitiated)
    }

    @ViewBuilder
    private var railHeader: some View {
        Group {
            if railExpanded {
                Wordmark(size: 30).padding(.leading, 34)
            } else {
                Text("A+")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(Wordmark.chrome)
                    .frame(width: Self.collapsed, alignment: .center)
            }
        }
        .transition(.opacity)
        .accessibilityHidden(true)
    }

    private var railBackground: some View {
        ZStack {
            // Collapsed: a soft leading scrim so the icons stay legible over
            // bright artwork without reading as a panel.
            LinearGradient(colors: [Palette.canvas.opacity(0.9), Palette.canvas.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .opacity(railExpanded ? 0 : 1)
            // Expanded: a solid floating panel.
            Rectangle().fill(Palette.surface.opacity(0.55))
                .background(Palette.canvas)
                .opacity(railExpanded ? 1 : 0)
        }
        .ignoresSafeArea()
    }

    private func select(_ item: Section) {
        if item == .switchMode {
            env.enter(mode.other)
            return
        }
        selection = item
        visited.insert(item)
        // Clicking a rail item commits it and dives into the content (the
        // section already switched on focus). Moving up/down without clicking
        // keeps you in the rail to browse. Focus is *moved* into the content
        // scope — clearing it instead let the engine fall back to the rail's
        // first item and switch to Home.
        withAnimation(Self.railAnimation) { diveToken &+= 1 }
    }

    // MARK: Content

    private var content: some View {
        ZStack {
            ForEach(primary + [.settings]) { section in
                if shouldMount(section) {
                    sectionView(section)
                        .opacity(section == selection ? 1 : 0)
                        .allowsHitTesting(section == selection)
                        .accessibilityHidden(section != selection)
                        .disabled(section != selection)
                        .zIndex(section == selection ? 1 : 0)
                }
            }
        }
        // A quick crossfade between sections instead of a hard cut as focus
        // moves down the rail.
        .animation(.easeInOut(duration: 0.16), value: selection)
    }

    /// The selected screen is always mounted. A screen you've visited stays
    /// mounted too — but only once the library has finished loading, so a cold
    /// import isn't shaping several off-screen screens at once.
    private func shouldMount(_ section: Section) -> Bool {
        section == selection || (visited.contains(section) && env.catalogComplete)
    }

    @ViewBuilder
    private func sectionView(_ section: Section) -> some View {
        switch section {
        case .home:      HomeView()
        case .search:    SearchView()
        case .liveTV:    LiveTVBrowseView()
        case .guide:     GuideView()
        case .movies:    VODBrowseView(kind: .movies)
        case .series:    VODBrowseView(kind: .series)
        case .favorites: FavoritesView()
        case .history:   if mode == .tv { ChannelHistoryView() } else { HistoryView() }
        case .settings:  SettingsView()
        case .switchMode: EmptyView()
        }
    }
}

/// Which mode's shell a screen is in — Search, Favorites and History show
/// only that mode's kind of content.
private struct AppModeKey: EnvironmentKey {
    static let defaultValue: AppMode = .vod
}

extension EnvironmentValues {
    var appMode: AppMode {
        get { self[AppModeKey.self] }
        set { self[AppModeKey.self] = newValue }
    }
}

/// "Menu goes back to the sidebar" — provided by the shell for every section
/// but Home; `nil` on Home so Menu there backgrounds the app.
private struct ReturnToSidebarKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var returnToSidebar: (() -> Void)? {
        get { self[ReturnToSidebarKey.self] }
        set { self[ReturnToSidebarKey.self] = newValue }
    }
}

/// Applies `.onExitCommand` only when there's something to do —
/// `.onExitCommand` always consumes the press, so with no handler it must not
/// be attached at all.
private struct MenuReturnsToSidebar: ViewModifier {
    /// Runs instead of returning to the sidebar when non-nil (e.g. the Guide
    /// closing its preview first).
    let first: (() -> Void)?
    @Environment(\.returnToSidebar) private var returnToSidebar

    @ViewBuilder
    func body(content: Content) -> some View {
        // The whole section is one focus region, so → from the sidebar always
        // finds it — tvOS otherwise only moves focus to something level with
        // the sidebar item (the Guide couldn't be entered).
        if let action = first ?? returnToSidebar {
            content.focusSection().onExitCommand(perform: action)
        } else {
            content.focusSection()
        }
    }
}

/// The content area's focus scope, for `sectionEntryFocus`.
private struct ContentFocusScopeKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

extension EnvironmentValues {
    var contentFocusScope: Namespace.ID? {
        get { self[ContentFocusScopeKey.self] }
        set { self[ContentFocusScopeKey.self] = newValue }
    }
}

/// Incremented by the shell each time a sidebar item is clicked.
private struct SectionDiveTokenKey: EnvironmentKey {
    static let defaultValue = 0
}

extension EnvironmentValues {
    var sectionDiveToken: Int {
        get { self[SectionDiveTokenKey.self] }
        set { self[SectionDiveTokenKey.self] = newValue }
    }
}

/// Marks the element focus should land on when the viewer clicks this
/// section's item in the sidebar. The shell bumps `sectionDiveToken`; the
/// visible section's entry element takes focus programmatically (the same
/// mechanism the Home hero uses at launch — `resetFocus` on the content scope
/// left focus in the rail). Hidden, kept-alive sections are disabled, so only
/// the visible one answers.
private struct SectionEntryFocus: ViewModifier {
    @Environment(\.isSectionEntry) private var isEntry
    @Environment(\.sectionDiveToken) private var diveToken
    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var focused: Bool

    @Environment(\.onCardFocused) private var onCardFocused

    func body(content: Content) -> some View {
        content
            .focused($focused)
            .onChange(of: diveToken) { _, _ in
                if isEntry && isEnabled { focused = true }
            }
            .onChange(of: focused) { _, isFocused in
                if isFocused { onCardFocused?() }
            }
    }
}

/// Called when the card a screen sets it on takes focus — used to warm a
/// detail page before the click and to know how deep in a grid you are.
private struct OnCardFocusedKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var onCardFocused: (() -> Void)? {
        get { self[OnCardFocusedKey.self] }
        set { self[OnCardFocusedKey.self] = newValue }
    }
}

extension View {
    /// Run `action` whenever this card (its `sectionEntryTarget` control) gets focus.
    func onCardFocused(_ action: @escaping () -> Void) -> some View {
        environment(\.onCardFocused, action)
    }
}

/// Set on the card that is a section's entry point; read by the focusable
/// control inside it (`sectionEntryTarget`).
private struct IsSectionEntryKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var isSectionEntry: Bool {
        get { self[IsSectionEntryKey.self] }
        set { self[IsSectionEntryKey.self] = newValue }
    }
}

extension View {
    /// Marks this card as where focus lands when the section is entered by
    /// clicking it in the sidebar. Pass `true` on exactly one card per section.
    func sectionEntryFocus(_ isEntry: Bool = true) -> some View {
        environment(\.isSectionEntry, isEntry)
    }

    /// Apply to the focusable control inside a card (its Button) — it takes
    /// focus on a sidebar click when its card is the section's entry.
    func sectionEntryTarget() -> some View {
        modifier(SectionEntryFocus())
    }
}

extension View {
    /// Apply to a section's **root** view, inside its NavigationStack: Menu
    /// there returns focus to the sidebar, while detail screens pushed on top
    /// keep the normal Menu = back one step.
    func menuReturnsToSidebar(first: (() -> Void)? = nil) -> some View {
        modifier(MenuReturnsToSidebar(first: first))
    }
}

private struct SidebarItem: View {
    let section: SidebarShell.Section
    let isSelected: Bool
    let expanded: Bool
    var titleOverride: String? = nil
    var iconOverride: String? = nil
    let action: () -> Void

    private var title: String { titleOverride ?? section.title }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Metrics.space2) {
                Image(systemName: iconOverride ?? section.icon)
                    .font(.system(size: 25))
                    .frame(width: 44, height: 30)
                if expanded {
                    Text(title)
                        .font(.dsBody)
                        .lineLimit(1)
                        .fixedSize()
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 36)   // keeps the icon column fixed across states
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipped()
        }
        .buttonStyle(SidebarButtonStyle(isSelected: isSelected, expanded: expanded))
        .accessibilityLabel(section == .switchMode ? "Switch to \(title)" : title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct SidebarButtonStyle: ButtonStyle {
    let isSelected: Bool
    let expanded: Bool

    func makeBody(configuration: Configuration) -> some View {
        SidebarButtonBody(configuration: configuration, isSelected: isSelected, expanded: expanded)
    }
}

private struct SidebarButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    let expanded: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .padding(.vertical, Metrics.space1 + 4)
            .foregroundStyle(textColor)
            .background(alignment: .leading) { highlight }
            .overlay(alignment: .leading) {
                // Slim brand marker on the active section (not while focused).
                if isSelected && !isFocused {
                    Capsule().fill(Palette.accent)
                        .frame(width: 4, height: 24)
                        .offset(x: 10)
                }
            }
            .scaleEffect(isFocused ? 1.04 : 1)
            .shadow(color: .black.opacity(isFocused ? 0.3 : 0), radius: isFocused ? 18 : 0, y: isFocused ? 8 : 0)
            .animation(Metrics.focusAnimation, value: isFocused)
    }

    /// Collapsed: a compact rounded backing behind the icon. Expanded: a
    /// full-width pill inset from the rail edges.
    @ViewBuilder
    private var highlight: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(fill)
            .frame(maxWidth: expanded ? .infinity : 72, alignment: .leading)
            .frame(height: 56)
            .padding(.leading, expanded ? Metrics.space2 : 22)
            .padding(.trailing, expanded ? Metrics.space2 : 0)
    }

    private var textColor: Color {
        if isFocused { return Palette.canvas }              // dark label on the bright highlight
        if isSelected { return Palette.textPrimary }
        return Palette.textSecondary
    }

    private var fill: Color {
        if isFocused { return Palette.focusFill }
        if isSelected { return .white.opacity(0.08) }
        return .clear
    }
}

/// Shown across the top when the Apple TV has no network — everything here needs
/// one (the provider, artwork, streams).
private struct OfflinePill: View {
    var body: some View {
        HStack(spacing: Metrics.space1) {
            Image(systemName: "wifi.slash")
            Text("You're offline — check your network")
        }
        .font(.dsCaption)
        .foregroundStyle(Palette.textPrimary)
        .padding(.horizontal, Metrics.space2)
        .padding(.vertical, Metrics.space1)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Palette.liveDot.opacity(0.5)))
        .padding(.top, Metrics.space2)
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityAddTraits(.isStaticText)
    }
}

/// Slim non-blocking status shown over any screen while the library imports or
/// if the last refresh failed.
private struct LibraryStatusPill: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        Group {
            switch env.loadState {
            case .failed(let error):
                pill {
                    HStack(spacing: Metrics.space1) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text(error.title)
                        FilterChip(label: "Try Again") { Task { await env.bootstrap(forceReload: true) } }
                    }
                }
            case .idle, .ready, .loading:
                // Import progress has its own pill, per mode.
                EmptyView()
            }
        }
        .padding(.top, Metrics.space2)
        .animation(.easeInOut, value: statusKey)
    }

    private var statusKey: Int {
        switch env.loadState {
        case .idle: return 0
        case .loading: return 1
        case .ready: return 2
        case .failed: return 3
        }
    }

    private func pill<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .font(.dsCaption)
            .foregroundStyle(Palette.textPrimary)
            .padding(.horizontal, Metrics.space2)
            .padding(.vertical, Metrics.space1)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.hairline))
    }
}
