import SwiftUI

/// The ordered set of channels the player can zap between, plus where we are in
/// it. Wrapping keeps prev/next infinite.
struct ChannelLineup {
    let channels: [Channel]
    let currentID: CatalogID

    var currentIndex: Int? { channels.firstIndex { $0.id == currentID } }

    func channel(offset: Int) -> Channel? {
        guard !channels.isEmpty, let index = currentIndex else { return nil }
        let count = channels.count
        return channels[((index + offset) % count + count) % count]
    }

    func moved(to id: CatalogID) -> ChannelLineup {
        ChannelLineup(channels: channels, currentID: id)
    }
}

/// Brief overlay shown in the top corner of the picture (clear of the
/// transport bar's title) when a channel changes,
/// like a TV's channel banner. Auto-dismissed by the caller.
struct ChannelBanner: View {
    struct Info: Identifiable, Equatable {
        let id = UUID()
        let channelName: String
        let category: String
        let nowPlaying: String?
        var logoURL: URL? = nil
    }

    let info: Info

    var body: some View {
        HStack(spacing: Metrics.space2) {
            ChannelArt(name: info.channelName, logoURL: info.logoURL)
                .frame(width: 128, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(info.channelName)
                    .font(.dsCardTitle)
                    .foregroundStyle(.white)
                Text(info.nowPlaying ?? info.category)
                    .font(.dsCaption)
                    .foregroundStyle(.white.opacity(0.75))
            }
            .lineLimit(1)
            .frame(maxWidth: 620, alignment: .leading)
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.trailing, Metrics.space2)
        .padding(Metrics.space2)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Palette.hairline)
        )
    }
}

/// Full-screen channel list for zapping — the video keeps playing behind it.
/// Menu button closes it.
struct ChannelZapPanel: View {
    let lineup: ChannelLineup
    /// Resolves "on now" for a page of channels in one go. One lookup per
    /// channel would be 60 round-trips to the store and the text would trickle
    /// in row by row.
    var nowTexts: (@MainActor ([Channel]) async -> [CatalogID: String])?
    let onPick: (Channel) -> Void
    let onClose: () -> Void

    @FocusState private var focused: CatalogID?
    @State private var nowByID: [CatalogID: String] = [:]
    /// Channels already looked up.
    @State private var asked: Set<CatalogID> = []

    var body: some View {
        ZStack(alignment: .topLeading) {
            Palette.canvas.opacity(0.96).ignoresSafeArea()

            VStack(alignment: .leading, spacing: Metrics.space3) {
                Text("Channels")
                    .font(.dsTitle)
                    .foregroundStyle(Palette.textPrimary)
                    .padding(.horizontal, Metrics.screenMargin)
                    .padding(.top, Metrics.space5)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: Metrics.space1) {
                            ForEach(lineup.channels) { channel in
                                row(channel)
                                    .id(channel.id)
                                    .focused($focused, equals: channel.id)
                            }
                        }
                        .padding(.horizontal, Metrics.screenMargin)
                        .padding(.bottom, Metrics.space6)
                    }
                    .onAppear {
                        focused = lineup.currentID
                        proxy.scrollTo(lineup.currentID, anchor: .center)
                    }
                }
            }
            .frame(maxWidth: 900, alignment: .leading)
        }
        .onExitCommand { onClose() }
        // What's on, for the channels around where you are — a big line-up
        // opened far down (or scrolled) fills in as you go.
        .task(id: focused) {
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            await loadNow(around: focused ?? lineup.currentID)
        }
    }

    private func loadNow(around id: CatalogID) async {
        guard let nowTexts, let index = lineup.channels.firstIndex(where: { $0.id == id }) else { return }
        let range = max(0, index - 30)..<min(lineup.channels.count, index + 31)
        let wanted = lineup.channels[range].filter { !asked.contains($0.id) }
        // Top up in batches, not one row at a time while scrolling.
        guard wanted.count > 12 || (asked.isEmpty && !wanted.isEmpty) else { return }
        asked.formUnion(wanted.map(\.id))
        nowByID.merge(await nowTexts(wanted)) { _, new in new }
    }

    private func row(_ channel: Channel) -> some View {
        Button { onPick(channel) } label: {
            HStack(spacing: Metrics.space2) {
                Image(systemName: "play.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(channel.id == lineup.currentID ? Palette.accent : .clear)
                ChannelArt(name: channel.name, logoURL: channel.logoURL)
                    .frame(width: 112, height: 63)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(channel.name)
                        .font(.dsCardTitle)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)
                    if let now = nowByID[channel.id] {
                        Text(now)
                            .font(.dsCaption)
                            .foregroundStyle(Palette.textTertiary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if channel.quality > .unknown {
                    Text(channel.quality.shortLabel)
                        .font(.dsTag)
                        .foregroundStyle(Palette.textTertiary)
                }
            }
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityLabel(channel.name + (nowByID[channel.id].map { ", now playing \($0)" } ?? ""))
        .accessibilityAddTraits(channel.id == lineup.currentID ? [.isButton, .isSelected] : .isButton)
    }
}

/// The "Channels" tab in the player's own Info panel (swipe down while
/// watching live TV): a strip of channels with what's on, the current one
/// marked. Click one to switch — the video never stops.
struct InfoPanelChannels: View {
    let channels: [Channel]
    let currentID: CatalogID
    let nowByID: [CatalogID: String]
    let onPick: (Channel) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: Metrics.space3) {
                    ForEach(channels) { channel in
                        Button { onPick(channel) } label: { cell(channel) }
                            .buttonStyle(.card)
                            .id(channel.id)
                            .accessibilityLabel(channel.name + (nowByID[channel.id].map { ", \($0)" } ?? ""))
                    }
                }
                .padding(.horizontal, Metrics.space6)
                .padding(.vertical, Metrics.space4)
            }
            .onAppear { proxy.scrollTo(currentID, anchor: .center) }
            .onChange(of: currentID) { _, id in proxy.scrollTo(id, anchor: .center) }
        }
    }

    private func cell(_ channel: Channel) -> some View {
        let current = channel.id == currentID
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: Metrics.space1) {
                if channel.sortIndex > 0 {
                    Text("\(channel.sortIndex)")
                        .font(.dsTag)
                        .foregroundStyle(Palette.textTertiary)
                        .monospacedDigit()
                }
                Text(channel.name)
                    .font(.dsCardTitle)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
            }
            Text(nowByID[channel.id] ?? channel.category)
                .font(.dsCaption)
                .foregroundStyle(Palette.textSecondary)
                .lineLimit(1)
            Text(current ? "WATCHING" : " ")
                .font(.dsTag)
                .tracking(Metrics.eyebrowTracking)
                .foregroundStyle(Palette.accent)
        }
        .padding(Metrics.space2)
        .frame(width: 320, alignment: .leading)
        .background(current ? Palette.accentSoft : .clear)
    }
}
