import Foundation

/// Minimal client for The Movie Database (v3). Used to enrich the provider's
/// often-bare catalog with real artwork, synopses and ratings.
///
/// Privacy: each request sends only the title and year being matched — nothing
/// about the user, their provider, or what they watch. The key lives in the
/// Keychain and is only sent to api.themoviedb.org.
public struct TMDBClient: Sendable {

    public struct Match: Sendable, Equatable {
        public let tmdbID: Int
        public let posterURL: URL?
        public let backdropURL: URL?
        public let overview: String?
        public let rating: Double?      // vote_average, 0…10
        public let year: Int?
    }

    public struct CastCredit: Sendable, Equatable, Codable {
        public let name: String
        public let character: String?
        public let profilePath: String?

        public var imageURL: URL? {
            profilePath.flatMap { URL(string: "https://image.tmdb.org/t/p/w185" + $0) }
        }
    }

    /// Second-call payload: the richer fields that only `/movie/{id}` or
    /// `/tv/{id}` return (with `append_to_response=credits`).
    public struct Details: Sendable, Equatable {
        public let tagline: String?
        public let genres: [String]
        public let runtime: Int?        // minutes
        public let cast: [String]       // top-billed names, in order
        public let castCredits: [CastCredit]
        public let voteCount: Int?
    }

    private let apiKey: String
    private let session: URLSession
    private let base = URL(string: "https://api.themoviedb.org/3/")!
    private static let posterBase = "https://image.tmdb.org/t/p/w500"
    private static let backdropBase = "https://image.tmdb.org/t/p/w1280"

    public init(apiKey: String, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.session = session
    }

    /// A v4 "API Read Access Token" is a JWT (three dot-separated base64 parts);
    /// a v3 key isn't. They authenticate differently.
    private var isBearerToken: Bool {
        apiKey.hasPrefix("eyJ") && apiKey.split(separator: ".").count == 3
    }

    public func search(title: String, year: Int?, isSeries: Bool) async throws -> Match? {
        let path = isSeries ? "search/tv" : "search/movie"
        var components = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        var query = [
            URLQueryItem(name: "query", value: title),
            // Never adult results: a loose match must not put adult artwork
            // on a mainstream or kids' title.
            URLQueryItem(name: "include_adult", value: "false"),
        ]
        if !isBearerToken {
            query.append(URLQueryItem(name: "api_key", value: apiKey))
        }
        if let year {
            query.append(URLQueryItem(name: isSeries ? "first_air_date_year" : "year", value: String(year)))
        }
        components.queryItems = query
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        if isBearerToken {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw TMDBError.badResponse(status: (response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let decoded = try JSONDecoder().decode(SearchResponse.self, from: data)
        // A year off by one (festival vs. Swedish release) is a hard filter
        // on TMDB: with nothing found, try once without it — `pick` still
        // prefers the right year.
        if decoded.results.isEmpty, year != nil {
            return try await search(title: title, year: nil, isSeries: isSeries)
        }
        guard let best = Self.pick(decoded.results, title: title, year: year) else { return nil }

        return Match(
            tmdbID: best.id,
            posterURL: best.poster_path.flatMap { URL(string: Self.posterBase + $0) },
            backdropURL: best.backdrop_path.flatMap { URL(string: Self.backdropBase + $0) },
            overview: best.overview?.isEmpty == false ? best.overview : nil,
            rating: (best.vote_average ?? 0) > 0 ? best.vote_average : nil,
            year: Self.year(from: best.release_date ?? best.first_air_date)
        )
    }

    /// Fetches cast, genres, runtime and tagline for a known TMDB id.
    public func details(tmdbID: Int, isSeries: Bool) async throws -> Details? {
        let path = (isSeries ? "tv/" : "movie/") + String(tmdbID)
        var components = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        var query = [URLQueryItem(name: "append_to_response", value: "credits")]
        if !isBearerToken {
            query.append(URLQueryItem(name: "api_key", value: apiKey))
        }
        components.queryItems = query
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        if isBearerToken {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw TMDBError.badResponse(status: (response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let decoded = try JSONDecoder().decode(DetailResponse.self, from: data)
        let runtime = decoded.runtime ?? decoded.episode_run_time?.first
        let billed = (decoded.credits?.cast ?? [])
            .sorted { ($0.order ?? 999) < ($1.order ?? 999) }
            .prefix(14)
            .compactMap { member -> CastCredit? in
                guard let name = member.name, !name.isEmpty else { return nil }
                return CastCredit(name: name,
                                  character: member.character?.isEmpty == false ? member.character : nil,
                                  profilePath: member.profile_path)
            }
        return Details(
            tagline: decoded.tagline?.isEmpty == false ? decoded.tagline : nil,
            genres: decoded.genres?.compactMap(\.name) ?? [],
            runtime: (runtime ?? 0) > 0 ? runtime : nil,
            cast: billed.map(\.name),
            castCredits: Array(billed),
            voteCount: decoded.vote_count
        )
    }

    public struct EpisodeStill: Sendable, Equatable {
        public let episodeNumber: Int
        public let stillURL: URL?
        public let name: String?
        public let overview: String?
    }

    /// Per-episode stills + text for one season of a known TV id.
    public func season(tvID: Int, seasonNumber: Int) async throws -> [EpisodeStill] {
        let path = "tv/\(tvID)/season/\(seasonNumber)"
        var components = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !isBearerToken {
            components.queryItems = [URLQueryItem(name: "api_key", value: apiKey)]
        }
        guard let url = components.url else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        if isBearerToken {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
            throw TMDBError.badResponse(status: (response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let decoded = try JSONDecoder().decode(SeasonResponse.self, from: data)
        return (decoded.episodes ?? []).compactMap { ep in
            guard let number = ep.episode_number else { return nil }
            return EpisodeStill(
                episodeNumber: number,
                stillURL: ep.still_path.flatMap { URL(string: "https://image.tmdb.org/t/p/w300" + $0) },
                name: ep.name?.isEmpty == false ? ep.name : nil,
                overview: ep.overview?.isEmpty == false ? ep.overview : nil
            )
        }
    }

    // MARK: - Matching

    private static func pick(_ results: [Result], title: String, year: Int?) -> Result? {
        guard !results.isEmpty else { return nil }
        let wanted = title.folded()
        // The name has to resemble the title — popularity and a poster alone
        // never win, or an unrelated popular film's artwork lands on it.
        func nameScore(_ r: Result) -> Int {
            let names = [r.title, r.name, r.original_title, r.original_name]
                .compactMap { $0?.folded() }.filter { !$0.isEmpty }
            guard !wanted.isEmpty else { return 0 }
            var best = 0
            for name in names {
                if name == wanted { best = max(best, 100) }
                else if name.hasPrefix(wanted) || wanted.hasPrefix(name) { best = max(best, 40) }
                else if min(name.count, wanted.count) >= 4, name.contains(wanted) || wanted.contains(name) {
                    best = max(best, 25)
                }
            }
            return best
        }
        func score(_ r: Result) -> Int {
            var s = nameScore(r)
            if let year, let ry = self.year(from: r.release_date ?? r.first_air_date) {
                if ry == year { s += 30 } else if abs(ry - year) <= 1 { s += 12 }
            }
            s += min(Int((r.popularity ?? 0) / 5), 20)
            if r.poster_path != nil { s += 10 }
            return s
        }
        return results.filter { nameScore($0) > 0 }.max { score($0) < score($1) }
    }

    private static func year(from dateString: String?) -> Int? {
        guard let s = dateString, s.count >= 4 else { return nil }
        return Int(s.prefix(4))
    }

    // MARK: - DTOs

    private struct SearchResponse: Decodable { let results: [Result] }

    private struct DetailResponse: Decodable {
        struct NamedID: Decodable { let name: String? }
        struct Credits: Decodable {
            struct Member: Decodable {
                let name: String?
                let character: String?
                let order: Int?
                let profile_path: String?
            }
            let cast: [Member]?
        }
        let tagline: String?
        let runtime: Int?
        let episode_run_time: [Int]?
        let genres: [NamedID]?
        let credits: Credits?
        let vote_count: Int?
    }

    private struct SeasonResponse: Decodable {
        struct Ep: Decodable {
            let episode_number: Int?
            let still_path: String?
            let name: String?
            let overview: String?
        }
        let episodes: [Ep]?
    }

    private struct Result: Decodable {
        let id: Int
        let title: String?
        let name: String?
        let original_title: String?
        let original_name: String?
        let overview: String?
        let poster_path: String?
        let backdrop_path: String?
        let vote_average: Double?
        let popularity: Double?
        let release_date: String?
        let first_air_date: String?
    }
}

public enum TMDBError: Error, Sendable {
    case badResponse(status: Int)
}

private extension String {
    func folded() -> String {
        folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
