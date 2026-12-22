import Foundation

/// The app is two apps in one: live TV, and films & series. The viewer picks
/// one at launch; each has its own sidebar, Home and search, so neither has to
/// load or show what belongs to the other.
public enum AppMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case tv
    case vod

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .tv:  return "TV Channels"
        case .vod: return "Movies & Series"
        }
    }

    public var tagline: String {
        switch self {
        case .tv:  return "Live channels and the TV guide"
        case .vod: return "Films and series, whenever you want"
        }
    }

    public var symbol: String {
        switch self {
        case .tv:  return "tv"
        case .vod: return "film.stack"
        }
    }

    public var other: AppMode { self == .tv ? .vod : .tv }
}
