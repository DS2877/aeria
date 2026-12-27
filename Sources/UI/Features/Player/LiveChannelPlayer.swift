import SwiftUI

/// "Click a channel, watch the channel" — the one way every screen starts live
/// TV. Resolves the stream, builds the zapping lineup (your regulars first) and
/// presents the full-screen player with channel up/down, the channel list and
/// the now-playing banner. Attach once per screen:
///
///     .liveChannelPlayer($watchingChannel)
///
/// and set the binding to a channel id to start watching.
struct LiveChannelPlayerModifier: ViewModifier {
    @Binding var channelID: CatalogID?
    @Environment(AppEnvironment.self) private var env
    @State private var session: Session?
    @State private var lineup: [Channel] = []

    /// What the player opens with. The line-up travels with the stream: a
    /// cover only sees the state from when this view was last drawn, so read
    /// from `lineup` directly the first channel opened on every screen had no
    /// channel up/down and no channel list.
    private struct Session: Identifiable {
        let playback: PlaybackItem
        let lineup: ChannelLineup
        var id: CatalogID { playback.id }
    }

    func body(content: Content) -> some View {
        content
            // The library changed (a refresh, another provider): the next
            // channel opened gets a fresh line-up.
            .onChange(of: env.catalogRevision) { _, _ in lineup = [] }
            .onChange(of: channelID) { _, id in
                guard let id else { return }
                Task { @MainActor in
                    if lineup.isEmpty {
                        lineup = await env.repository.channels(in: nil, sort: .number, page: 0, pageSize: 3000)
                    }
                    // A channel beyond the first 3,000 (big providers) joins the
                    // line-up so channel up/down work from it.
                    if !lineup.contains(where: { $0.id == id }), let channel = await env.repository.channel(id: id) {
                        lineup.insert(channel, at: 0)
                    }
                    if let playback = await env.playback(forChannel: id) {
                        session = Session(playback: playback,
                                          lineup: ChannelLineup(channels: lineup, currentID: playback.id))
                    } else {
                        channelID = nil
                    }
                }
            }
            .fullScreenCover(item: $session, onDismiss: { channelID = nil }) { session in
                PlayerScreen(
                    item: session.playback,
                    lineup: session.lineup,
                    makePlayback: { channel in await env.playback(forChannel: channel.id) },
                    nowText: { channel in
                        guard let epgID = channel.epgID else { return nil }
                        return await env.repository.nowPlaying(forEPGID: epgID, at: .now)?.title
                    },
                    nowTexts: { channels in
                        let now = Date()
                        let window = DateInterval(start: now.addingTimeInterval(-4 * 3600),
                                                  end: now.addingTimeInterval(4 * 3600))
                        let epg = await env.repository.epgIndex(forEPGIDs: channels.compactMap(\.epgID),
                                                                in: window)
                        var out: [CatalogID: String] = [:]
                        for channel in channels {
                            guard let epgID = channel.epgID,
                                  let event = epg.nowPlaying(forChannel: epgID, at: now) else { continue }
                            out[channel.id] = event.title
                        }
                        return out
                    },
                    preferredAudio: env.preferences.preferences.preferredAudioLanguages,
                    preferredSubtitle: env.preferences.preferences.preferredSubtitleLanguage
                ) { id, kind, position, duration in
                    env.recordProgress(id: id, kind: kind, position: position, duration: duration)
                }
            }
    }
}

extension View {
    /// Present live playback for whichever channel `channelID` is set to.
    func liveChannelPlayer(_ channelID: Binding<CatalogID?>) -> some View {
        modifier(LiveChannelPlayerModifier(channelID: channelID))
    }
}

/// Long-press actions every channel card offers: open its info page, and
/// heart / un-heart it.
struct ChannelContextMenu: View {
    let channelID: CatalogID
    let onInfo: () -> Void
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        Button(action: onInfo) {
            Label("Channel Info & Schedule", systemImage: "info.circle")
        }
        let isFavorite = env.favorites.isFavorite(channelID)
        Button {
            env.favorites.toggle(id: channelID, kind: .liveChannel)
        } label: {
            Label(isFavorite ? "Remove from Favorites" : "Add to Favorites",
                  systemImage: isFavorite ? "heart.slash" : "heart")
        }
    }
}
