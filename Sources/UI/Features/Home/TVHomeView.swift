import SwiftUI

/// The TV Home, built for one thing above all: getting to live TV in one
/// click. A quiet header with the time; then the channels you watched last
/// as large tiles (the first takes focus); then what's on now, what starts
/// soon, and a shelf per kind of channel. One tile system throughout — the
/// programme leads, the channel identifies it, a hairline shows how far in.
struct TVHomeLayout: View {
    let content: TVHomeContent
    /// A live tile was clicked: watch that channel.
    let onPlay: (CatalogID) -> Void
    /// Open a channel's page (its schedule).
    let onOpen: (CatalogID) -> Void

    @Environment(\.sectionDiveToken) private var shellDiveToken
    @Environment(\.isEnabled) private var isEnabled
    /// Bumped once when the layout first appears: the shell's own "land on
    /// Home's first item" can fire before the shelves exist (a first build),
    /// which left focus in the sidebar.
    @State private var launchBump = 0
    @State private var claimedFocus = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TVHomeHeader()
                    .padding(.horizontal, Metrics.screenMargin)
                    .padding(.top, Metrics.space5)
                    .padding(.bottom, Metrics.space3)

                LazyVStack(alignment: .leading, spacing: Metrics.space5) {
                    ForEach(Array(content.shelves.enumerated()), id: \.element.id) { index, shelf in
                        TVShelfView(shelf: shelf, isFirst: index == 0, onPlay: onPlay, onOpen: onOpen)
                    }
                }
            }
            .padding(.bottom, Metrics.space7)
        }
        .environment(\.sectionDiveToken, shellDiveToken &+ launchBump)
        .task {
            guard !claimedFocus else { return }
            claimedFocus = true
            try? await Task.sleep(for: .milliseconds(250))
            if isEnabled { launchBump &+= 1 }
        }
    }
}

// MARK: - Header

/// The time, large and calm — live TV is about *now*.
private struct TVHomeHeader: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 10)) { context in
            HStack(alignment: .firstTextBaseline, spacing: Metrics.space3) {
                Text(context.date.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)
                    .monospacedDigit()
                Text(context.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                Spacer()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Shelf

private struct TVShelfView: View {
    let shelf: TVShelf
    let isFirst: Bool
    let onPlay: (CatalogID) -> Void
    let onOpen: (CatalogID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.space2) {
            HStack(alignment: .firstTextBaseline, spacing: Metrics.space2) {
                Text(shelf.title)
                    .font(.dsSectionHeader)
                    .foregroundStyle(Palette.textPrimary)
                if let subtitle = shelf.subtitle {
                    Text(subtitle).font(.dsCaption).foregroundStyle(Palette.textTertiary)
                }
            }
            .padding(.horizontal, Metrics.screenMargin)
            .accessibilityAddTraits(.isHeader)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: spacing) {
                    ForEach(Array(shelf.tiles.enumerated()), id: \.element.id) { index, tile in
                        TVTileButton(tile: tile, style: shelf.style) {
                            shelf.style == .upcoming ? onOpen(tile.channelID) : onPlay(tile.channelID)
                        }
                        .sectionEntryFocus(isFirst && index == 0)
                        .contextMenu {
                            ChannelContextMenu(channelID: tile.channelID) { onOpen(tile.channelID) }
                        }
                    }
                }
                .padding(.horizontal, Metrics.screenMargin)
                .padding(.vertical, Metrics.space3)   // room for the focus lift
            }
        }
        .focusSection()
    }

    private var spacing: CGFloat { shelf.style == .featured ? 48 : 40 }
}

// MARK: - Tile

private struct TVTileButton: View {
    let tile: TVTile
    let style: TVShelf.Style
    let action: () -> Void

    private var size: CGSize {
        style == .featured ? CGSize(width: 640, height: 360) : CGSize(width: 420, height: 236)
    }

    var body: some View {
        Button(action: action) {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                ZStack(alignment: .bottomLeading) {
                    ChannelBackdrop(name: tile.channelName, logoURL: tile.logoURL, style: style)
                    if style == .upcoming {
                        UpcomingCaption(tile: tile, now: context.date)
                    } else {
                        LiveCaption(tile: tile, featured: style == .featured, now: context.date)
                    }
                }
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: style == .featured ? 22 : 18, style: .continuous))
            }
        }
        .buttonStyle(.card)
        .sectionEntryTarget()
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if let programme = tile.programme {
            return style == .upcoming
                ? "\(programme), starts at \(tile.start?.formatted(date: .omitted, time: .shortened) ?? ""), \(tile.channelName)"
                : "\(tile.channelName), now playing \(programme)"
        }
        return tile.channelName
    }
}

/// The channel's identity as the tile's image: its logo on a deep,
/// per-channel tone — or a clean monogram when there's no logo.
private struct ChannelBackdrop: View {
    let name: String
    let logoURL: URL?
    let style: TVShelf.Style

    var body: some View {
        ZStack {
            LinearGradient(colors: [tone(brightness: 0.34), tone(brightness: 0.13)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [.white.opacity(0.10), .clear],
                           center: .init(x: 0.5, y: 0.28), startRadius: 0, endRadius: 320)
            GeometryReader { geo in
                Group {
                    if let logoURL {
                        CachedImage(url: logoURL, contentMode: .fit, size: .logo) { monogram(geo.size) }
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    } else {
                        monogram(geo.size)
                    }
                }
                .frame(width: geo.size.width * 0.42, height: geo.size.height * (style == .upcoming ? 0.30 : 0.36))
                .position(x: style == .upcoming ? geo.size.width * 0.74 : geo.size.width * 0.5,
                          y: geo.size.height * (style == .upcoming ? 0.26 : 0.30))
                .opacity(style == .upcoming ? 0.75 : 1)
            }
        }
    }

    private func monogram(_ size: CGSize) -> some View {
        Text(Self.initials(name))
            .font(.system(size: size.height * 0.24, weight: .heavy, design: .rounded))
            .foregroundStyle(.white.opacity(0.92))
            .minimumScaleFactor(0.5)
    }

    /// "SE | Aurora 1 HD" → "A1"; tags and quality markers ignored.
    static func initials(_ name: String) -> String {
        let noise: Set<String> = ["hd", "fhd", "uhd", "sd", "4k", "se", "tv", "|", "-", "1080p", "720p"]
        let words = name.split(whereSeparator: { $0 == " " || $0 == "|" || $0 == ":" })
            .map(String.init)
            .filter { !noise.contains($0.lowercased()) && !$0.hasPrefix("[") }
        // One word ending in a number keeps it: "Aurora2" → "A2".
        if words.count == 1, let word = words.first, let first = word.first, !first.isNumber {
            let digits = word.reversed().prefix { $0.isNumber }
            if !digits.isEmpty { return (String(first) + String(digits.reversed().prefix(2))).uppercased() }
        }
        let picked = words.prefix(2).compactMap { word -> String? in
            word.first.map { $0.isNumber ? String(word.prefix(2)) : String($0) }
        }
        return picked.joined().uppercased().isEmpty ? String(name.prefix(2)).uppercased() : picked.joined().uppercased()
    }

    /// A stable hue per channel, kept dark and only gently saturated.
    private func tone(brightness: Double) -> Color {
        var hash: UInt64 = 5381
        for byte in name.utf8 { hash = (hash &* 33) &+ UInt64(byte) }
        let hue = Double(hash % 360) / 360
        return Color(hue: hue, saturation: 0.42, brightness: brightness)
    }
}

/// Live tile text: LIVE · channel, the programme, time left / next, and a
/// progress hairline along the bottom edge.
private struct LiveCaption: View {
    let tile: TVTile
    let featured: Bool
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: featured ? 8 : 6) {
            HStack(spacing: 8) {
                if tile.programme != nil { LiveBadge() }
                Text(tile.channelName.uppercased())
                    .font(.system(size: featured ? 20 : 17, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
            }
            Text(tile.programme ?? tile.category)
                .font(.system(size: featured ? 34 : 26, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(featured ? 2 : 1)
            if let meta = metaLine {
                Text(meta)
                    .font(.system(size: featured ? 22 : 18, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, featured ? 28 : 22)
        .padding(.bottom, featured ? 26 : 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .background(alignment: .bottom) {
            LinearGradient(colors: [.clear, .black.opacity(0.55), .black.opacity(0.85)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: featured ? 230 : 160)
        }
        .overlay(alignment: .bottom) {
            if let progress = tile.progress(at: now) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(.white.opacity(0.18))
                        Rectangle().fill(.white).frame(width: geo.size.width * progress)
                    }
                }
                .frame(height: 5)
            }
        }
    }

    private var metaLine: String? {
        guard let stop = tile.stop, tile.programme != nil else { return nil }
        let left = max(1, Int(stop.timeIntervalSince(now) / 60))
        let leftText = left >= 60 ? "\(left / 60) h \(left % 60) min left" : "\(left) min left"
        if featured, let next = tile.nextTitle, let nextStart = tile.nextStart {
            return "\(leftText) · Next \(nextStart.formatted(date: .omitted, time: .shortened)) \(next)"
        }
        return leftText
    }
}

/// Starting Soon: the start time leads, large, with how long until.
private struct UpcomingCaption: View {
    let tile: TVTile
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let start = tile.start {
                Text(start.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                Text(until(start))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Palette.accent)
            }
            Spacer(minLength: 0)
            Text(tile.programme ?? "")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Text(tile.channelName)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.25), .black.opacity(0.8)],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    private func until(_ start: Date) -> String {
        let minutes = Int(start.timeIntervalSince(now) / 60)
        if minutes <= 0 { return "Starting now" }
        return "In \(minutes) min"
    }
}
