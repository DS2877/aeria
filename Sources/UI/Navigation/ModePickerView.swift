import SwiftUI

/// The app's front door: TV Channels or Movies & Series.
///
/// Quiet and dark, the way the Apple TV app greets you: two large panels
/// that show what's actually behind them — what's live right now, and the
/// newest posters in your library — rather than icons. The focused panel
/// lifts (system card motion) while the other recedes, and the room behind
/// takes on its colour. Focus waits on the mode used last, so getting back
/// to where you were is a single click.
struct ModePickerView: View {
    @Environment(AppEnvironment.self) private var env
    @FocusState private var focused: AppMode?
    @State private var preview = ModePreview()

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                header
                    .padding(.top, 90)
                Spacer(minLength: Metrics.space5)
                HStack(spacing: 56) {
                    ForEach(AppMode.allCases) { mode in
                        ModePanel(mode: mode, preview: preview, progress: env.loadProgress(for: mode),
                                  isFocused: focused == mode,
                                  dimmed: focused != nil && focused != mode) {
                            env.enter(mode)
                        }
                        .focused($focused, equals: mode)
                    }
                }
                .focusSection()
                Spacer(minLength: Metrics.space5)
                footer
                    .padding(.bottom, 70)
            }
        }
        .defaultFocus($focused, env.lastAppMode)
        .task(id: env.catalogRevision) { preview = await ModePreview.load(env.repository) }
        .task {
            // Land on the mode used last, even when the engine already placed
            // focus before this view settled.
            try? await Task.sleep(for: .milliseconds(150))
            if focused == nil { focused = env.lastAppMode }
        }
    }

    private var header: some View {
        VStack(spacing: Metrics.space2) {
            Wordmark(size: 40)
            Text("What would you like to watch?")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if env.loadState.isImporting {
            Label("Your library is still loading — you can start watching right away.",
                  systemImage: "arrow.triangle.2.circlepath")
                .font(.dsCaption)
                .foregroundStyle(Palette.textTertiary)
        } else {
            Text("Press Menu on Home to switch at any time")
                .font(.dsCaption)
                .foregroundStyle(Palette.textTertiary)
        }
    }

    /// Near-black, with a soft wash of the focused mode's tint rising from
    /// behind its panel.
    private var backdrop: some View {
        ZStack {
            Palette.canvas
            RadialGradient(colors: [(focused ?? env.lastAppMode).tint.opacity(0.20), .clear],
                           center: .init(x: focused == .vod ? 0.72 : 0.28, y: 0.62),
                           startRadius: 60, endRadius: 1100)
            LinearGradient(colors: [.black.opacity(0.55), .clear, .black.opacity(0.35)],
                           startPoint: .top, endPoint: .bottom)
        }
        .animation(.easeInOut(duration: 0.6), value: focused)
        .ignoresSafeArea()
    }
}

// MARK: - Panel

private struct ModePanel: View {
    let mode: AppMode
    let preview: ModePreview
    /// Set while this mode's lists are still loading on a first import.
    let progress: ModeLoadProgress?
    let isFocused: Bool
    let dimmed: Bool
    let action: () -> Void

    static let size = CGSize(width: 760, height: 520)

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                showcase
                    .frame(height: 330)
                    .frame(maxWidth: .infinity)
                    .clipped()
                caption
                    .padding(.horizontal, Metrics.space4)
                    .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .background(panelBackground)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(.white.opacity(isFocused ? 0.16 : 0.07), lineWidth: 1)
            )
        }
        .buttonStyle(.card)
        .opacity(dimmed ? 0.55 : 1)
        .animation(.easeInOut(duration: 0.3), value: dimmed)
        .accessibilityLabel(mode.title)
        .accessibilityHint([mode.tagline, preview.summary[mode]].compactMap { $0 }.joined(separator: ". "))
    }

    private var panelBackground: some View {
        ZStack {
            Palette.surface
            LinearGradient(colors: [mode.tint.opacity(isFocused ? 0.30 : 0.16), .clear],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    private var caption: some View {
        HStack(alignment: .center, spacing: Metrics.space3) {
            VStack(alignment: .leading, spacing: 6) {
                Text(mode.title)
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)
                if let progress {
                    // Still loading: say how far — choosing it puts it first.
                    HStack(spacing: Metrics.space2) {
                        CreepingProgressBar(progress: progress)
                            .frame(width: 220, height: 6)
                        CreepingPercent(progress: progress)
                            .font(.dsCaption.weight(.semibold))
                            .foregroundStyle(Palette.textSecondary)
                            .monospacedDigit()
                    }
                    .padding(.vertical, 8)
                } else {
                    Text(preview.summary[mode] ?? mode.tagline)
                        .font(.dsBody)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Palette.textSecondary.opacity(isFocused ? 1 : 0))
        }
    }

    @ViewBuilder
    private var showcase: some View {
        switch mode {
        case .tv:  LiveNowShowcase(rows: preview.live)
        case .vod: PosterShowcase(items: preview.posters)
        }
    }
}

// MARK: - TV: what's on right now

private struct LiveNowShowcase: View {
    let rows: [ModePreview.LiveRow]

    var body: some View {
        if rows.isEmpty {
            EmptyShowcase(symbol: "tv", text: "Live channels and the TV guide")
        } else {
            VStack(alignment: .leading, spacing: Metrics.space2) {
                HStack(spacing: 8) {
                    LiveBadge()
                    Text("ON NOW").font(.dsTag).foregroundStyle(Palette.textSecondary)
                }
                ForEach(rows) { row in
                    HStack(spacing: Metrics.space2) {
                        ZStack {
                            GeneratedArtwork(seed: row.channel)
                            if let logo = row.logoURL {
                                CachedImage(url: logo, contentMode: .fit, size: .logo) { monogram(row.channel) }
                                    .padding(8)
                            } else {
                                monogram(row.channel)
                            }
                        }
                        .frame(width: 96, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 5) {
                            Text(row.title)
                                .font(.system(size: 26, weight: .semibold))
                                .foregroundStyle(Palette.textPrimary)
                                .lineLimit(1)
                            HStack(spacing: Metrics.space1) {
                                Text(row.channel)
                                    .font(.dsCaption)
                                    .foregroundStyle(Palette.textSecondary)
                                    .lineLimit(1)
                                ProgressBar(value: row.progress)
                                    .frame(width: 110, height: 4)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Metrics.space4)
            .padding(.top, Metrics.space3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func monogram(_ name: String) -> some View {
        Text(name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased())
            .font(.system(size: 22, weight: .bold, design: .rounded))
            .foregroundStyle(.white.opacity(0.85))
    }
}

private struct ProgressBar: View {
    let value: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.14))
                Capsule().fill(Palette.textSecondary)
                    .frame(width: geo.size.width * min(1, max(0, value)))
            }
        }
    }
}

// MARK: - Movies & Series: a fan of the newest posters

private struct PosterShowcase: View {
    let items: [ModePreview.Poster]

    /// Centre poster largest and in front; neighbours step back and tilt.
    private static let slots: [(x: CGFloat, scale: CGFloat, angle: Double, z: Double)] = [
        (0, 1.0, 0, 5), (-150, 0.86, -6, 4), (150, 0.86, 6, 4), (-280, 0.74, -11, 3), (280, 0.74, 11, 3),
    ]

    var body: some View {
        if items.isEmpty {
            EmptyShowcase(symbol: "film.stack", text: "Films and series, whenever you want")
        } else {
            ZStack {
                ForEach(Array(items.prefix(Self.slots.count).enumerated()), id: \.element.id) { index, item in
                    let slot = Self.slots[index]
                    EnrichedArtwork(ref: item.ref, providerURL: item.url)
                        .frame(width: 180, height: 270)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.55), radius: 18, y: 10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(.black.opacity(index == 0 ? 0 : 0.18 * Double(index / 2 + 1)))
                        )
                        .scaleEffect(slot.scale)
                        .rotationEffect(.degrees(slot.angle), anchor: .bottom)
                        .offset(x: slot.x, y: index == 0 ? 0 : 14)
                        .zIndex(slot.z)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, Metrics.space3)
        }
    }
}

private struct EmptyShowcase: View {
    let symbol: String
    let text: String
    var body: some View {
        VStack(spacing: Metrics.space2) {
            Image(systemName: symbol)
                .font(.system(size: 80, weight: .light))
                .foregroundStyle(Palette.textSecondary)
            Text(text).font(.dsBody).foregroundStyle(Palette.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Data

/// What the two panels show: a few channels live right now, the newest
/// posters, and a count under each title.
struct ModePreview {
    struct LiveRow: Identifiable {
        let id: String
        let channel: String
        let title: String
        let logoURL: URL?
        let progress: Double
    }

    struct Poster: Identifiable {
        let id: CatalogID
        let ref: ArtworkRef
        let url: URL?
    }

    var live: [LiveRow] = []
    var posters: [Poster] = []
    var summary: [AppMode: String] = [:]

    static func load(_ repository: any CatalogQuerying) async -> ModePreview {
        var out = ModePreview()
        let now = Date()

        // Live: the first channels that have something on right now.
        for channel in await repository.guideChannels(limit: 12) {
            guard out.live.count < 3, let epgID = channel.epgID,
                  let event = await repository.nowPlaying(forEPGID: epgID, at: now) else { continue }
            let length = event.stop.timeIntervalSince(event.start)
            out.live.append(LiveRow(
                id: channel.id.rawValue, channel: channel.name, title: event.title,
                logoURL: channel.logoURL,
                progress: length > 0 ? now.timeIntervalSince(event.start) / length : 0
            ))
        }

        // Posters: newest films and series, interleaved.
        let movies = await repository.newestMovies(limit: 3)
        let series = await repository.newestSeries(limit: 2)
        var mixed: [Poster] = []
        for i in 0..<max(movies.count, series.count) {
            if i < movies.count {
                let m = movies[i]
                mixed.append(Poster(id: m.id, ref: ArtworkRef(id: m.id, title: m.title, year: m.year, isSeries: false),
                                    url: m.posterURL))
            }
            if i < series.count {
                let s = series[i]
                mixed.append(Poster(id: s.id, ref: ArtworkRef(id: s.id, title: s.title, year: s.year, isSeries: true),
                                    url: s.posterURL))
            }
        }
        out.posters = mixed

        // Counts.
        let channels = await repository.channelsCount(in: nil)
        let movieCount = await repository.moviesCount(filter: CatalogFilter())
        let seriesCount = await repository.seriesCount(filter: CatalogFilter())
        func n(_ count: Int, _ one: String, _ many: String) -> String? {
            count > 0 ? "\(count.formatted()) \(count == 1 ? one : many)" : nil
        }
        out.summary[.tv] = n(channels, "channel", "channels")
        let vod = [n(movieCount, "movie", "movies"), n(seriesCount, "series", "series")].compactMap { $0 }
        if !vod.isEmpty { out.summary[.vod] = vod.joined(separator: " · ") }
        return out
    }
}

private extension AppMode {
    /// A restrained tint per mode — a cool blue for live TV, a warm rose
    /// for films — used only as a wash, never as a flat fill.
    var tint: Color {
        switch self {
        case .tv:  return Color(red: 0.30, green: 0.55, blue: 1.0)
        case .vod: return Color(red: 0.95, green: 0.38, blue: 0.52)
        }
    }
}
