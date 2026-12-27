import SwiftUI

/// A removable/selectable pill used for interpreted search filters and browse
/// filters.
public struct FilterChip: View {
    let label: String
    let isSelected: Bool
    let showsRemoveIcon: Bool
    let icon: String?
    let action: () -> Void

    public init(
        label: String,
        isSelected: Bool = false,
        showsRemoveIcon: Bool = false,
        icon: String? = nil,
        action: @escaping () -> Void
    ) {
        self.label = label
        self.isSelected = isSelected
        self.showsRemoveIcon = showsRemoveIcon
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 16, weight: .semibold)) }
                Text(label)
                if showsRemoveIcon {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .bold))
                }
            }
        }
        .buttonStyle(ChipButtonStyle(isSelected: isSelected))
        .accessibilityLabel(showsRemoveIcon ? "Remove filter: \(label)" : label)
        .accessibilityAddTraits(isSelected && !showsRemoveIcon ? [.isButton, .isSelected] : .isButton)
    }
}

/// Focus fills the chip bright with a dark label, like every other button in
/// the app; the accent outline means "on". The focus state is read inside the
/// style — outside the button it is never reported.
private struct ChipButtonStyle: ButtonStyle {
    let isSelected: Bool
    func makeBody(configuration: Configuration) -> some View {
        ChipBody(configuration: configuration, isSelected: isSelected)
    }
}

private struct ChipBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .font(.dsTag)
            .lineLimit(1)
            .foregroundStyle(isFocused ? Palette.canvas : (isSelected ? Palette.textPrimary : Palette.textSecondary))
            .padding(.horizontal, Metrics.space2 + 2)
            .padding(.vertical, Metrics.space1 + 3)
            .background(Capsule().fill(isFocused ? Palette.focusFill
                                       : (isSelected ? Palette.accentSoft : Palette.surface)))
            .overlay(Capsule().strokeBorder(isSelected ? Palette.accent : (isFocused ? .clear : Palette.hairline),
                                            lineWidth: 2))
            .scaleEffect(isFocused ? 1.06 : 1)
            .shadow(color: .black.opacity(isFocused ? 0.4 : 0), radius: 16, y: 8)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(Metrics.focusAnimation, value: isFocused)
    }
}
