import SwiftUI

/// "Starting now" — shown over any screen when a programme the user asked to
/// be reminded about begins. Play/Pause on the remote watches it.
struct ReminderBanner: View {
    let reminder: Reminder

    var body: some View {
        HStack(spacing: Metrics.space3) {
            ChannelArt(name: reminder.channelName, logoURL: nil)
                .frame(width: 128, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Image(systemName: "bell.fill").foregroundStyle(Palette.accent)
                    Text(reminder.start > Date() ? "STARTING NOW" : "STARTED \(minutesAgo) MIN AGO")
                        .font(.dsTag)
                        .tracking(Metrics.eyebrowTracking)
                        .foregroundStyle(Palette.textSecondary)
                }
                Text(reminder.title)
                    .font(.dsCardTitle)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                Text(reminder.channelName)
                    .font(.dsCaption)
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: Metrics.space2)
            HStack(spacing: 10) {
                Image(systemName: "playpause.fill")
                Text("Watch")
            }
            .font(.system(size: 24, weight: .semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 22).padding(.vertical, 12)
            .background(.white, in: Capsule())
        }
        .padding(Metrics.space2)
        .frame(width: 860)
        // Solid: a material over a near-black screen all but disappears.
        .background(Palette.surfaceElevated, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.14)))
        .shadow(color: .black.opacity(0.5), radius: 30, y: 12)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(reminder.title) on \(reminder.channelName) is starting. Press Play Pause to watch.")
    }

    private var minutesAgo: Int {
        max(1, Int(Date().timeIntervalSince(reminder.start) / 60))
    }
}

/// The reminder over the player — whatever's on, the programme you asked about
/// is starting: Watch switches to it, Not Now (or Menu) carries on.
struct ReminderPrompt: View {
    let reminder: Reminder
    let onWatch: () -> Void
    let onDismiss: () -> Void

    private enum Choice { case watch, dismiss }
    @FocusState private var focused: Choice?

    var body: some View {
        VStack {
            HStack(spacing: Metrics.space3) {
                ChannelArt(name: reminder.channelName, logoURL: nil)
                    .frame(width: 128, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: "bell.fill").foregroundStyle(Palette.accent)
                        Text("STARTING NOW")
                            .font(.dsTag)
                            .tracking(Metrics.eyebrowTracking)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    Text(reminder.title)
                        .font(.dsCardTitle)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(1)
                    Text(reminder.channelName)
                        .font(.dsCaption)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: Metrics.space2)
                Button("Not Now", action: onDismiss)
                    .buttonStyle(SecondaryButtonStyle())
                    .focused($focused, equals: .dismiss)
                Button(action: onWatch) {
                    Label("Watch", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .focused($focused, equals: .watch)
            }
            .padding(Metrics.space2)
            .frame(width: 1180)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Palette.hairline))
            .shadow(color: .black.opacity(0.5), radius: 30, y: 12)
            .padding(.top, Metrics.space5)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { focused = .watch }
        .onExitCommand(perform: onDismiss)
        // Not answered in a minute and a half: carry on watching.
        .task {
            try? await Task.sleep(for: .seconds(90))
            onDismiss()
        }
    }
}
