import SwiftUI

/// The top of the TV Home: what's on right now on the channels you watch —
/// the programme big, the channel's logo, how far in it is and what's next.
/// Rotates through up to five channels while nothing in it is focused; one
/// click on "Watch Live" plays.
struct LiveHeroBanner: View {
    let items: [LiveHeroItem]
    let onWatch: (CatalogID) -> Void
    let onGuide: (CatalogID) -> Void

    static let height: CGFloat = 640
    /// How far the first row rides up into the banner's fade.
    static let shelfOverlap: CGFloat = 120

    private enum Control: Hashable { case watch, guide }
    @FocusState private var focused: Control?
    @State private var index = 0
    @Environment(\.sectionDiveToken) private var diveToken
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var current: LiveHeroItem? {
        items.isEmpty ? nil : items[min(index, items.count - 1)]
    }

    var body: some View {
        if let item = current {
            ZStack(alignment: .bottomLeading) {
                background(item)
                content(item)
            }
            .frame(height: Self.height)
            .frame(maxWidth: .infinity)
            .clipped()
            .onChange(of: diveToken) { _, _ in if isEnabled { focused = .watch } }
            .task(id: items.map(\.id)) {
                if index >= items.count { index = 0 }
                guard items.count > 1, !reduceMotion else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(8))
                    guard !Task.isCancelled, focused == nil else { continue }
                    withAnimation(.easeInOut(duration: 0.5)) { index = (index + 1) % items.count }
                }
            }
        }
    }

    private func background(_ item: LiveHeroItem) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.07, green: 0.16, blue: 0.40), Palette.canvas],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
            // The channel's logo, huge and soft, as the "artwork" — only a
            // real logo; a generated placeholder would just be a grey box.
            if item.logoURL != nil {
                ArtworkView(url: item.logoURL, title: item.channelName, aspect: 1, style: .poster, size: .logo)
                    .frame(width: 520, height: 520)
                    .blur(radius: 1)
                    .opacity(0.22)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                    .padding(.trailing, Metrics.screenMargin)
                    .id(item.id)
                    .transition(.opacity)
            }
            LinearGradient(colors: [.clear, Palette.canvas], startPoint: .center, endPoint: .bottom)
        }
    }

    private func content(_ item: LiveHeroItem) -> some View {
        VStack(alignment: .leading, spacing: Metrics.space2) {
            HStack(spacing: Metrics.space1) {
                LiveBadge()
                Text("\(item.channelName.uppercased()) · \(item.reason.uppercased())")
                    .font(.dsTag)
                    .tracking(Metrics.eyebrowTracking)
                    .foregroundStyle(Palette.textSecondary)
            }
            Text(item.programTitle)
                .font(.dsHero)
                .tracking(Metrics.heroTracking)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Palette.textPrimary)
                .id("title-\(item.id.rawValue)")
                .transition(.opacity)
            // Ticks on its own — "min left" and the bar stay true while the
            // banner sits on screen.
            TimelineView(.periodic(from: .now, by: 30)) { context in
                HStack(spacing: Metrics.space2) {
                    Text(timeLine(item, now: context.date))
                        .font(.dsCaption).foregroundStyle(Palette.textSecondary)
                    ProgressView(value: item.progress(at: context.date)).tint(Palette.accent).frame(width: 260)
                }
            }
            if let text = item.programDescription, !text.isEmpty {
                Text(text)
                    .font(.dsBody).foregroundStyle(Palette.textSecondary)
                    .lineLimit(2)
                    .frame(maxWidth: 1000, alignment: .leading)
            }
            if let next = item.nextTitle, let at = item.nextStart {
                Text("Next \(at.formatted(date: .omitted, time: .shortened)): \(next)")
                    .font(.dsCaption).foregroundStyle(Palette.textTertiary)
                    .lineLimit(1)
            }
            HStack(spacing: Metrics.space2) {
                Button { onWatch(item.channelID) } label: {
                    Label("Watch Live", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .focused($focused, equals: .watch)

                Button { onGuide(item.channelID) } label: {
                    Label("Schedule", systemImage: "list.bullet.rectangle")
                }
                .buttonStyle(SecondaryButtonStyle())
                .focused($focused, equals: .guide)

                if items.count > 1 {
                    HStack(spacing: 8) {
                        ForEach(items.indices, id: \.self) { i in
                            Capsule().fill(i == index ? Palette.textPrimary : Palette.textTertiary)
                                .frame(width: i == index ? 22 : 8, height: 8)
                        }
                    }
                    .padding(.leading, Metrics.space3)
                    .accessibilityHidden(true)
                }
            }
            .padding(.top, Metrics.space1)
        }
        .padding(.horizontal, Metrics.screenMargin)
        .padding(.bottom, Self.shelfOverlap + Metrics.space4)
    }

    private func timeLine(_ item: LiveHeroItem, now: Date) -> String {
        let start = item.start.formatted(date: .omitted, time: .shortened)
        let end = item.stop.formatted(date: .omitted, time: .shortened)
        let left = max(0, Int(item.stop.timeIntervalSince(now) / 60))
        return "\(start)–\(end) · \(left) min left"
    }
}
