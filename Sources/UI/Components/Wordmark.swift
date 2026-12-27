import SwiftUI

/// The Aeria+ wordmark — "Aeria+" in a heavy weight with a soft silver
/// vertical gradient (a hard chrome band read as a cut through the letters at
/// menu size). Used in the sidebar header and
/// anywhere the brand name is shown as a mark (not as body copy).
struct Wordmark: View {
    var size: CGFloat = 30

    static let chrome = LinearGradient(
        stops: [
            .init(color: Color(white: 1.00), location: 0.15),
            .init(color: Color(white: 0.86), location: 0.55),
            .init(color: Color(white: 0.66), location: 0.90),
        ],
        startPoint: .top, endPoint: .bottom)

    var body: some View {
        Text("Aeria+")
            .font(.system(size: size, weight: .heavy))
            .tracking(-size * 0.02)
            .foregroundStyle(Self.chrome)
            .shadow(color: .black.opacity(0.35), radius: size * 0.06, y: size * 0.03)
            .accessibilityLabel("Aeria plus")
    }
}
