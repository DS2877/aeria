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

    /// The player is up. When it closes, focus goes back to the first tile —
    /// the channel just watched, now first in Jump Back In — not the rail.
    var isWatching = false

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
        .onChange(of: isWatching) { was, now in
            guard was, !now else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                if isEnabled { launchBump &+= 1 }
            }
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
    @Environment(AppEnvironment.self) private var env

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
                            if shelf.style == .upcoming, let start = tile.start, let title = tile.programme {
                                let isSet = env.reminders.isSet(channelID: tile.channelID, start: start)
                                Button {
                                    env.reminders.toggle(channelID: tile.channelID, channelName: tile.channelName,
                                                         title: title, start: start)
                                } label: {
                                    Label(isSet ? "Remove Reminder" : "Remind Me",
                                          systemImage: isSet ? "bell.slash" : "bell")
                                }
                            }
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
    @Environment(AppEnvironment.self) private var env

    private var reminded: Bool {
        guard style == .upcoming, let start = tile.start else { return false }
        return env.reminders.isSet(channelID: tile.channelID, start: start)
    }

    private var size: CGSize {
        style == .featured ? CGSize(width: 640, height: 360) : CGSize(width: 420, height: 236)
    }

    var body: some View {
        Button(action: action) {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                ZStack(alignment: .bottomLeading) {
                    ChannelArt(name: tile.channelName, logoURL: tile.logoURL,
                               placement: style == .upcoming ? .trailing : .top)
                    if style == .upcoming {
                        UpcomingCaption(tile: tile, now: context.date, reminded: reminded)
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
    var reminded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let start = tile.start {
                Text(start.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                HStack(spacing: 6) {
                    if reminded { Image(systemName: "bell.fill") }
                    Text(until(start))
                }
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
