import SwiftUI

/// How a first import is shown: what's done, what's running, what's left —
/// never a bare spinner. The bar moves on its own between steps, easing
/// towards the next one, so it always feels like progress, and jumps ahead
/// the moment a step really finishes.

/// The full panel, shown where a screen has nothing to show yet.
struct ModeLoadingView: View {
    let progress: ModeLoadProgress

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.space4) {
            VStack(alignment: .leading, spacing: Metrics.space1) {
                Text(title)
                    .font(.system(size: 52, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)
                Text(subtitle)
                    .font(.dsBody)
                    .foregroundStyle(Palette.textSecondary)
            }

            VStack(alignment: .leading, spacing: Metrics.space2) {
                CreepingProgressBar(progress: progress)
                    .frame(height: 10)
                HStack {
                    Text("Step \(min(progress.current + 1, progress.steps.count)) of \(progress.steps.count)")
                    Spacer()
                    CreepingPercent(progress: progress)
                }
                .font(.dsCaption.weight(.semibold))
                .foregroundStyle(Palette.textSecondary)
                .monospacedDigit()
            }

            VStack(alignment: .leading, spacing: Metrics.space2) {
                ForEach(Array(progress.steps.enumerated()), id: \.offset) { index, step in
                    StepRow(label: step, state: state(of: index))
                }
            }
            .padding(.top, Metrics.space1)
        }
        .frame(maxWidth: 820, alignment: .leading)
        .padding(Metrics.space6)
        .background(Palette.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).strokeBorder(Palette.hairline))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(subtitle)")
    }

    private var title: String {
        progress.mode == .tv ? "Getting your channels ready" : "Getting your movies and series ready"
    }

    private var subtitle: String {
        if let other = progress.waitingOn {
            return other == .vod
                ? "Finishing your movies first — your channels are next."
                : "Finishing your channels first — movies and series are next."
        }
        let left = progress.steps.count - progress.current
        return left <= 1 ? "Almost there." : "\(left) steps left. Everything you need is fetched first."
    }

    private func state(of index: Int) -> StepRow.State {
        if index < progress.current { return .done }
        if index == progress.current { return progress.waitingOn == nil ? .active : .pending }
        return .pending
    }
}

private struct StepRow: View {
    enum State { case done, active, pending }
    let label: String
    let state: State

    var body: some View {
        HStack(spacing: Metrics.space2) {
            ZStack {
                switch state {
                case .done:
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Palette.accent)
                case .active:
                    ProgressView().controlSize(.small).tint(Palette.textPrimary)
                case .pending:
                    Circle().strokeBorder(Palette.textTertiary, lineWidth: 2)
                        .frame(width: 26, height: 26)
                }
            }
            .font(.system(size: 30))
            .frame(width: 36, height: 36)
            Text(label)
                .font(.dsBody.weight(state == .active ? .semibold : .regular))
                .foregroundStyle(state == .pending ? Palette.textTertiary : Palette.textPrimary)
        }
        .animation(.easeInOut(duration: 0.3), value: state)
    }
}

/// Small and out of the way, over a screen that already shows something
/// while the rest loads.
struct ModeLoadingPill: View {
    let progress: ModeLoadProgress

    var body: some View {
        HStack(spacing: Metrics.space2) {
            ProgressView().controlSize(.small).tint(Palette.textPrimary)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: Metrics.space1) {
                    Text(label).font(.dsCaption.weight(.semibold)).foregroundStyle(Palette.textPrimary)
                    CreepingPercent(progress: progress)
                        .font(.dsCaption).foregroundStyle(Palette.textSecondary)
                        .monospacedDigit()
                }
                CreepingProgressBar(progress: progress)
                    .frame(width: 260, height: 5)
            }
        }
        .padding(.horizontal, Metrics.space3)
        .padding(.vertical, Metrics.space2)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Palette.hairline))
        .accessibilityElement(children: .combine)
    }

    private var label: String {
        if progress.waitingOn != nil { return progress.mode == .tv ? "Channels up next" : "Films up next" }
        let step = progress.steps[min(progress.current, progress.steps.count - 1)]
        return "Loading \(step.lowercased())"
    }
}

/// Set by a screen showing the full panel, so the corner pill steps aside.
struct FullLoadingShownKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

// MARK: - Creeping progress

/// The shown value: steps done, plus an easing creep through the current
/// step that never reaches its end on its own (~85% after a minute).
private func creepingValue(_ progress: ModeLoadProgress, since start: Date, at now: Date) -> Double {
    let count = Double(max(progress.steps.count, 1))
    let base = Double(progress.current) / count
    guard progress.waitingOn == nil else { return base }
    let elapsed = max(0, now.timeIntervalSince(start))
    let creep = 0.85 * (1 - exp(-elapsed / 25))
    return min(1, base + creep / count)
}

struct CreepingProgressBar: View {
    let progress: ModeLoadProgress
    @State private var stepStart = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15)) { context in
            let value = creepingValue(progress, since: stepStart, at: context.date)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.10))
                    Capsule()
                        .fill(LinearGradient(colors: [Palette.accent, Palette.accent.opacity(0.75)],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(geo.size.height, geo.size.width * value))
                }
            }
        }
        .onChange(of: progress.current) { _, _ in stepStart = Date() }
        .onChange(of: progress.mode) { _, _ in stepStart = Date() }
    }
}

struct CreepingPercent: View {
    let progress: ModeLoadProgress
    @State private var stepStart = Date()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            Text("\(Int((creepingValue(progress, since: stepStart, at: context.date) * 100).rounded()))%")
        }
        .onChange(of: progress.current) { _, _ in stepStart = Date() }
    }
}
