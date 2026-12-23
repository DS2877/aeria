import SwiftUI

/// The app's front door: TV Channels or Movies & Series. Two large cards;
/// focus waits on the one used last, so getting back to where you were is a
/// single click. Each card says what's live or new behind it.
struct ModePickerView: View {
    @Environment(AppEnvironment.self) private var env
    @FocusState private var focused: AppMode?
    /// "140 channels" / "2,431 movies · 312 series" under each card.
    @State private var summary: [AppMode: String] = [:]

    var body: some View {
        ZStack {
            background
            VStack(spacing: Metrics.space6) {
                VStack(spacing: Metrics.space2) {
                    Wordmark(size: 54)
                    Text("What would you like to watch?")
                        .font(.dsSectionHeader)
                        .foregroundStyle(Palette.textSecondary)
                }
                HStack(spacing: Metrics.space5) {
                    ForEach(AppMode.allCases) { mode in
                        ModeCard(mode: mode, isFocused: focused == mode, summary: summary[mode]) {
                            env.enter(mode)
                        }
                        .focused($focused, equals: mode)
                    }
                }
                .focusSection()
                if env.loadState.isImporting {
                    Label("Your library is still loading — you can start watching right away.",
                          systemImage: "arrow.triangle.2.circlepath")
                        .font(.dsCaption)
                        .foregroundStyle(Palette.textTertiary)
                }
            }
        }
        .defaultFocus($focused, env.lastAppMode)
        .task(id: env.catalogRevision) { await loadSummary() }
        .task {
            // Land on the mode used last, even when the engine already placed
            // focus before this view settled.
            try? await Task.sleep(for: .milliseconds(150))
            if focused == nil { focused = env.lastAppMode }
        }
    }

    private func loadSummary() async {
        let channels = await env.repository.channelsCount(in: nil)
        let movies = await env.repository.moviesCount(filter: CatalogFilter())
        let series = await env.repository.seriesCount(filter: CatalogFilter())
        func n(_ count: Int, _ noun: String) -> String? {
            count > 0 ? "\(count.formatted()) \(noun)\(count == 1 ? "" : "s")" : nil
        }
        var out: [AppMode: String] = [:]
        out[.tv] = n(channels, "channel")
        let vod = [n(movies, "movie"), n(series, "series")].compactMap { $0 }
            .map { $0.replacingOccurrences(of: "seriess", with: "series") }
        if !vod.isEmpty { out[.vod] = vod.joined(separator: " · ") }
        summary = out
    }

    private var background: some View {
        ZStack {
            Palette.canvas
            RadialGradient(colors: [Palette.accent.opacity(0.22), .clear],
                           center: .init(x: focused == .vod ? 0.72 : 0.28, y: 0.55),
                           startRadius: 40, endRadius: 900)
                .animation(.easeInOut(duration: 0.5), value: focused)
        }
        .ignoresSafeArea()
    }
}

private struct ModeCard: View {
    let mode: AppMode
    let isFocused: Bool
    let summary: String?
    let action: () -> Void

    static let size = CGSize(width: 620, height: 400)

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: mode.symbol)
                    .font(.system(size: 150, weight: .semibold))
                    .foregroundStyle(.white.opacity(isFocused ? 0.32 : 0.18))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(Metrics.space5)
                VStack(alignment: .leading, spacing: Metrics.space1) {
                    Text(mode.title)
                        .font(.system(size: 52, weight: .bold))
                        .foregroundStyle(.white)
                    Text(mode.tagline)
                        .font(.dsBody)
                        .foregroundStyle(.white.opacity(0.8))
                    if let summary {
                        Text(summary)
                            .font(.dsCaption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.65))
                            .padding(.top, 2)
                    }
                }
                .padding(Metrics.space5)
            }
            .frame(width: Self.size.width, height: Self.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.card)
        .accessibilityLabel(mode.title)
        .accessibilityHint([mode.tagline, summary].compactMap { $0 }.joined(separator: ". "))
    }

    private var gradient: [Color] {
        switch mode {
        case .tv:  return [Color(red: 0.13, green: 0.36, blue: 0.85), Color(red: 0.05, green: 0.12, blue: 0.35)]
        case .vod: return [Color(red: 0.62, green: 0.18, blue: 0.42), Color(red: 0.20, green: 0.06, blue: 0.22)]
        }
    }
}
