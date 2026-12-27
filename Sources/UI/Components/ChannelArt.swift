import SwiftUI

/// A channel's artwork, the same everywhere: the logo (or a bold monogram) on
/// a deep tone of the channel's own — stable per channel, never two greys.
struct ChannelArt: View {
    enum Placement {
        /// Logo in the middle — the caption sits outside the card.
        case centered
        /// Logo in the upper part — a caption overlays the lower part.
        case top
        /// Small, top trailing — the card leads with something else (a time).
        case trailing
    }

    let name: String
    let logoURL: URL?
    var placement: Placement = .centered

    var body: some View {
        ZStack {
            LinearGradient(colors: [Self.tone(name, brightness: 0.34), Self.tone(name, brightness: 0.13)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [.white.opacity(0.10), .clear],
                           center: .init(x: 0.5, y: placement == .centered ? 0.45 : 0.28),
                           startRadius: 0, endRadius: 320)
            GeometryReader { geo in
                Group {
                    if let logoURL {
                        CachedImage(url: logoURL, contentMode: .fit, size: .logo) { monogram(geo.size) }
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    } else {
                        monogram(geo.size)
                    }
                }
                .frame(width: geo.size.width * (placement == .centered ? 0.5 : 0.42),
                       height: geo.size.height * height)
                .position(x: geo.size.width * (placement == .trailing ? 0.74 : 0.5),
                          y: geo.size.height * y)
                .opacity(placement == .trailing ? 0.75 : 1)
            }
        }
    }

    private var height: CGFloat {
        switch placement {
        case .centered: 0.46
        case .top: 0.36
        case .trailing: 0.30
        }
    }

    private var y: CGFloat {
        switch placement {
        case .centered: 0.5
        case .top: 0.30
        case .trailing: 0.26
        }
    }

    private func monogram(_ size: CGSize) -> some View {
        Text(Self.initials(name))
            .font(.system(size: size.height * (placement == .centered ? 0.30 : 0.24),
                          weight: .heavy, design: .rounded))
            .foregroundStyle(.white.opacity(0.92))
            .minimumScaleFactor(0.5)
            .lineLimit(1)
    }

    /// "SE | Aurora 1 HD" → "A1", "Aurora2" → "A2", "Arena Sport 1" → "AS1"; tags and quality markers ignored.
    static func initials(_ name: String) -> String {
        let noise: Set<String> = ["hd", "fhd", "uhd", "sd", "4k", "se", "tv", "|", "-", "1080p", "720p"]
        let words = name.split(whereSeparator: { $0 == " " || $0 == "|" || $0 == ":" })
            .map(String.init)
            .filter { !noise.contains($0.lowercased()) && !$0.hasPrefix("[") }
        if words.count == 1, let word = words.first, let first = word.first, !first.isNumber {
            let digits = word.reversed().prefix { $0.isNumber }
            if !digits.isEmpty { return (String(first) + String(digits.reversed().prefix(2))).uppercased() }
        }
        let picked = words.prefix(3).compactMap { word -> String? in
            guard let first = word.first else { return nil }
            guard first.isNumber else { return String(first) }
            // "001" is 1, not "00".
            let number = word.drop { $0 == "0" }
            return number.isEmpty ? "0" : String(number.prefix(2))
        }.joined().uppercased()
        return picked.isEmpty ? String(name.prefix(2)).uppercased() : picked
    }

    /// A stable hue per channel, kept dark and only gently saturated.
    static func tone(_ name: String, brightness: Double) -> Color {
        var hash: UInt64 = 5381
        for byte in name.utf8 { hash = (hash &* 33) &+ UInt64(byte) }
        return Color(hue: Double(hash % 360) / 360, saturation: 0.42, brightness: brightness)
    }
}
