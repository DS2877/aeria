import SwiftUI

/// Live channel screen: what's on now, what's next, a "Later today" schedule,
/// and the controls to start watching or favourite the channel.
struct ChannelDetailView: View {
    let channelID: CatalogID

    @Environment(AppEnvironment.self) private var env
    @State private var channel: Channel?
    @State private var schedule: [EPGEvent] = []
    @State private var playback: PlaybackItem?
    @State private var lineup: [Channel] = []
    @State private var now = Date()

    var body: some View {
        Group {
            if let channel {
                DetailScaffold(title: channel.name, backdropURL: nil) {
                    header(channel)
                    controls(channel)
                    if let live = liveEvent {
                        onNow(live)
                    }
                    laterToday
                    LanguageSummary(audio: channel.audioLanguages, subtitles: channel.subtitleLanguages)
                }
            } else {
                ProgressView().controlSize(.large)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: channelID) { await load() }
        .task {
            // Keep "on now" / progress fresh without a Combine timer.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                now = Date()
                // Left open for hours: fetch the next stretch of the schedule.
                if let last = schedule.last, last.stop < now.addingTimeInterval(2 * 3600) {
                    await loadSchedule()
                }
            }
        }
        // The guide may still be importing when this opens — pick it up as it
        // lands (and the channel itself, for a deep link).
        .onChange(of: env.catalogRevision) { _, _ in
            Task { if channel == nil { await load() } else { await loadSchedule() } }
        }
        .fullScreenCover(item: $playback) { item in
            PlayerScreen(
                item: item,
                lineup: ChannelLineup(channels: lineup, currentID: item.id),
                makePlayback: { channel in await env.playback(forChannel: channel.id) },
                nowText: { channel in
                    guard let epgID = channel.epgID else { return nil }
                    return await env.repository.nowPlaying(forEPGID: epgID, at: .now)?.title
                },
                nowTexts: { channels in
                    // One windowed query for the whole page of the zap list.
                    let now = Date()
                    let window = DateInterval(start: now.addingTimeInterval(-4 * 3600),
                                              end: now.addingTimeInterval(4 * 3600))
                    let epg = await env.repository.epgIndex(
                        forEPGIDs: channels.compactMap(\.epgID), in: window
                    )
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

    // MARK: - Data

    private func load() async {
        channel = await env.repository.channel(id: channelID)
        await loadSchedule()
        if lineup.isEmpty {
            // "For you" order — enough for zapping through nearby channels.
            lineup = await env.repository.channels(in: nil, sort: .number, page: 0, pageSize: 3000)
        }
        // A channel further down a big line-up still zaps from where it is.
        if let channel, !lineup.contains(where: { $0.id == channel.id }) {
            lineup.insert(channel, at: 0)
        }
    }

    private func loadSchedule() async {
        guard let epgID = channel?.epgID else { return }
        let window = DateInterval(start: Date().addingTimeInterval(-3600),
                                  end: Date().addingTimeInterval(12 * 3600))
        schedule = await env.repository.epgEvents(forEPGID: epgID, in: window)
    }

    private var liveEvent: EPGEvent? { schedule.first { $0.isLive(at: now) } }

    private var upcoming: [EPGEvent] {
        schedule.filter { $0.start > now }.prefix(8).map { $0 }
    }

    // MARK: - Sections

    @ViewBuilder
    private func header(_ channel: Channel) -> some View {
        HStack(alignment: .bottom, spacing: Metrics.space4) {
            ChannelArt(name: channel.name, logoURL: channel.logoURL)
                .frame(width: 320, height: 180)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.cardCornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Metrics.cardCornerRadius, style: .continuous).strokeBorder(Palette.hairline))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Metrics.space2) {
                Text(channel.name).font(.dsHero).tracking(Metrics.heroTracking).lineLimit(2)
                MetadataLine([
                    channel.category,
                    channel.quality > .unknown ? channel.quality.shortLabel : nil,
                    channel.countryCode,
                ])
            }
        }
    }

    @ViewBuilder
    private func controls(_ channel: Channel) -> some View {
        HStack(spacing: Metrics.space2) {
            Button {
                Task { playback = await env.playback(forChannel: channel.id) }
            } label: {
                Label("Watch Live", systemImage: "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle())

            Button {
                env.favorites.toggle(id: channel.id, kind: .liveChannel)
            } label: {
                Image(systemName: env.favorites.isFavorite(channel.id) ? "heart.fill" : "heart")
                    .symbolEffect(.bounce, value: env.favorites.isFavorite(channel.id))
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityLabel(env.favorites.isFavorite(channel.id) ? "Remove from Favorites" : "Add to Favorites")
        }
    }

    @ViewBuilder
    private func onNow(_ event: EPGEvent) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("On now").font(.dsCaption).foregroundStyle(Palette.textTertiary)
            Text(event.title).font(.dsCardTitle).foregroundStyle(Palette.textPrimary)
            if let desc = event.description, !desc.isEmpty {
                Text(desc).font(.dsCaption).foregroundStyle(Palette.textSecondary).lineLimit(3)
                    .frame(maxWidth: 900, alignment: .leading)
            }
            ProgressView(value: event.progress(at: now)).tint(Palette.accent).frame(maxWidth: 520)
            Text("\(timeLabel(event.start))–\(timeLabel(event.stop))")
                .font(.dsTag).foregroundStyle(Palette.textTertiary)
        }
    }

    @ViewBuilder
    private var laterToday: some View {
        let items = upcoming
        if !items.isEmpty, let channel {
            VStack(alignment: .leading, spacing: Metrics.space2) {
                HStack(alignment: .firstTextBaseline, spacing: Metrics.space2) {
                    Text("Later today").font(.dsSectionHeader).foregroundStyle(Palette.textPrimary)
                    Text("Select a programme to be reminded when it starts")
                        .font(.dsCaption).foregroundStyle(Palette.textTertiary)
                }
                ForEach(items) { event in
                    let isSet = env.reminders.isSet(channelID: channel.id, start: event.start)
                    Button {
                        env.reminders.toggle(channelID: channel.id, channelName: channel.name,
                                             title: event.title, start: event.start)
                    } label: {
                        HStack(alignment: .center, spacing: Metrics.space3) {
                            Text(timeLabel(event.start))
                                .font(.dsCardTitle)
                                .monospacedDigit()
                                .lineLimit(1)
                                .fixedSize()
                                // Room for "12:00 AM" (12-hour regions) as well as "00:00".
                                .frame(minWidth: 130, alignment: .leading)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(event.title).font(.dsCardTitle).lineLimit(1)
                                if let subtitle = event.subtitle ?? event.category, !subtitle.isEmpty {
                                    Text(subtitle).font(.dsTag).opacity(0.65).lineLimit(1)
                                }
                            }
                            Spacer(minLength: Metrics.space2)
                            Image(systemName: isSet ? "bell.fill" : "bell")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(isSet ? Palette.accent : Palette.textTertiary)
                                .symbolEffect(.bounce, value: isSet)
                        }
                    }
                    .buttonStyle(RowButtonStyle())
                    .frame(maxWidth: 1100, alignment: .leading)
                    .accessibilityLabel("\(timeLabel(event.start)), \(event.title)")
                    .accessibilityValue(isSet ? "Reminder set" : "")
                    .accessibilityHint(isSet ? "Removes the reminder" : "Reminds you when it starts")
                }
            }
            .focusSection()
        }
    }

    private func timeLabel(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}
