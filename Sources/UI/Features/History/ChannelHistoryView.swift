import SwiftUI

/// History in the TV mode: the channels you've tuned in to, most recent first,
/// with what's on now. A click plays; long-press for the schedule or to heart.
struct ChannelHistoryView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var channels: [Channel] = []
    @State private var now: [CatalogID: EPGEvent] = [:]
    @State private var path: [AppRoute] = []
    @State private var watching: CatalogID?
    @State private var confirmClear = false

    private let columns = Array(repeating: GridItem(.fixed(Metrics.wideCardWidth), spacing: Metrics.cardSpacing),
                                count: 4)

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if channels.isEmpty {
                    EmptyStateView(icon: "clock.arrow.circlepath", title: "Nothing watched yet",
                                   message: "Channels you watch show up here, most recent first.")
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Metrics.space3) {
                            HStack {
                                Text("Recently Watched").font(.dsTitle).accessibilityAddTraits(.isHeader)
                                Spacer()
                                Button(role: .destructive) { confirmClear = true } label: {
                                    Label("Clear", systemImage: "trash")
                                }
                                .buttonStyle(.bordered)
                            }
                            .padding(.horizontal, Metrics.screenMargin)
                            .padding(.top, Metrics.space4)
                            .focusSection()

                            LazyVGrid(columns: columns, alignment: .leading, spacing: Metrics.gridSpacing) {
                                ForEach(channels) { channel in
                                    let event = now[channel.id]
                                    ChannelCard(name: channel.name, logoURL: channel.logoURL,
                                                nowTitle: event?.title, quality: channel.quality,
                                                nowProgress: event.map { $0.progress(at: .now) },
                                                channelNumber: channel.sortIndex) {
                                        watching = channel.id
                                    }
                                    .sectionEntryFocus(channel.id == channels.first?.id)
                                    .contextMenu {
                                        ChannelContextMenu(channelID: channel.id) { path.append(.channel(channel.id)) }
                                    }
                                }
                            }
                            .padding(.horizontal, Metrics.screenMargin)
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
        .alert("Clear recently watched channels?", isPresented: $confirmClear) {
            Button("Clear", role: .destructive) {
                env.clearChannelHistory()
                channels = []
            }
            Button("Cancel", role: .cancel) {}
        }
        // A channel watched anywhere (here, Home, Live TV, the Guide) moves to
        // the top; the library landing fills a first, empty visit.
        .task(id: "\(env.channelHistoryRevision)-\(env.catalogRevision)-\(env.clockRevision)-\(watching == nil)") {
            if watching == nil { await reload() }
        }
    }

    private func reload() async {
        let ids = env.channelHistory.recent(limit: 40)
        let byID = Dictionary((await env.repository.channels(ids: ids)).map { ($0.id, $0) },
                              uniquingKeysWith: { a, _ in a })
        let ordered = ids.compactMap { byID[$0] }
        let t = Date()
        let epg = await env.repository.epgIndex(forEPGIDs: ordered.compactMap(\.epgID),
                                                in: DateInterval(start: t.addingTimeInterval(-4 * 3600), end: t))
        var current: [CatalogID: EPGEvent] = [:]
        for c in ordered {
            if let id = c.epgID, let e = epg.nowPlaying(forChannel: id, at: t) { current[c.id] = e }
        }
        channels = ordered
        now = current
    }
}
