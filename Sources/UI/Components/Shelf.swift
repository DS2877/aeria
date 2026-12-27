import SwiftUI

/// A titled horizontal rail. Lazy so only visible cards render — the pattern
/// the whole app uses for large libraries.
public struct Shelf<Item: Identifiable, Card: View>: View {
    let title: String
    let subtitle: String?
    let items: [Item]
    /// When set, the header becomes a "see all" link into the ambient
    /// `NavigationStack`.
    let headerRoute: AppRoute?
    @ViewBuilder let card: (Item) -> Card

    public init(
        title: String,
        subtitle: String? = nil,
        items: [Item],
        headerRoute: AppRoute? = nil,
        @ViewBuilder card: @escaping (Item) -> Card
    ) {
        self.title = title
        self.subtitle = subtitle
        self.items = items
        self.headerRoute = headerRoute
        self.card = card
    }

    public var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Metrics.space2) {
                header
                    .padding(.horizontal, Metrics.screenMargin)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: Metrics.cardSpacing) {
                        ForEach(items) { item in
                            card(item)
                        }
                    }
                    .padding(.horizontal, Metrics.screenMargin)
                    .padding(.vertical, Metrics.space4)   // room for the focus lift + its shadow
                }
            }
            .focusSection()
        }
    }

    @ViewBuilder
    private var header: some View {
        if let headerRoute {
            NavigationLink(value: headerRoute) {
                HStack(spacing: Metrics.space1) {
                    Text(title).font(.dsSectionHeader)
                    if let subtitle {
                        Text(subtitle).font(.dsCaption).opacity(0.6)
                    }
                    Image(systemName: "chevron.right")
                        .font(.dsCaption)
                        .opacity(0.6)
                }
            }
            .buttonStyle(SeeAllLinkStyle())
            .accessibilityLabel("See all \(title)")
        } else {
            SectionHeader(title, subtitle: subtitle)
        }
    }
}

/// A shelf's "see all" header link: a plain heading until focused, then the same
/// white pill as every other button — a tinted chevron alone was easy to miss.
private struct SeeAllLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SeeAllLinkBody(configuration: configuration)
    }
}

private struct SeeAllLinkBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isFocused) private var isFocused
    var body: some View {
        HStack(spacing: 0) {
            configuration.label
                .lineLimit(1)
                .foregroundStyle(isFocused ? Palette.canvas : Palette.textPrimary)
                .padding(.horizontal, Metrics.space2)
                .padding(.vertical, 8)
                .background(Capsule().fill(isFocused ? Palette.focusFill : .clear))
                // The pill grows around the text; the text stays in line with
                // every other heading.
                .padding(.horizontal, -Metrics.space2)
                .padding(.vertical, -8)
            // Full width, so ↑ from any card in the row still reaches it.
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .animation(Metrics.focusAnimation, value: isFocused)
    }
}
