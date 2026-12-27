import SwiftUI

public struct SectionHeader: View {
    let title: String
    let subtitle: String?

    public init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.dsSectionHeader).foregroundStyle(Palette.textPrimary)
            if let subtitle {
                Text(subtitle).font(.dsCaption).foregroundStyle(Palette.textTertiary)
            }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

/// A screen's title bar — same size, same place, on every section.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: Metrics.space2) {
            Text(title)
                .font(.dsTitle)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Metrics.space2)
            trailing()
        }
        // A taller trailing button doesn't move the title.
        .frame(height: 48)
        .padding(.top, Metrics.space3)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(_ title: String) { self.init(title: title) { EmptyView() } }
}

extension View {
    /// For a caption under a `.card`: steps down with the card's focus lift, so
    /// the enlarged artwork never covers it.
    func movesWithCardLift(_ lifted: Bool, by distance: CGFloat) -> some View {
        offset(y: lifted ? distance : 0)
            .animation(Metrics.focusAnimation, value: lifted)
    }
}
