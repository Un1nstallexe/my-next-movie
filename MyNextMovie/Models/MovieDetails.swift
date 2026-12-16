import Foundation

private let directorJob = "Director"
private let trailerSite = "YouTube"
private let trailerType = "Trailer"
private let youTubeWatchAddress = "https://www.youtube.com/watch?v="
private let tmdbProfileImageAddress = "https://image.tmdb.org/t/p/w185"
private let tmdbLogoImageAddress = "https://image.tmdb.org/t/p/w92"
private let minutesInHour = 60

let watchRegionCode = Locale.current.region?.identifier ?? "PL"

nonisolated struct MovieDetails: Decodable {
    let id: Int
    let tagline: String
    let runtime: Int?
    let credits: Credits
    let videos: VideoList
    let releaseDates: ReleaseDateList
    let watchProviders: WatchProviderList
    let recommendations: TMDBMoviePage

    enum CodingKeys: String, CodingKey {
        case id
        case tagline
        case runtime
        case credits
        case videos
        case releaseDates
        case watchProviders = "watch/providers"
        case recommendations
    }
}

nonisolated struct Credits: Decodable {
    let cast: [CastMember]
    let crew: [CrewMember]
}

nonisolated struct CastMember: Identifiable, Decodable {
    let id: Int
    let name: String
    let character: String
    let profilePath: String?
}

nonisolated struct CrewMember: Decodable {
    let id: Int
    let name: String
    let job: String
}

nonisolated struct VideoList: Decodable {
    let results: [Video]
}

nonisolated struct Video: Decodable {
    let key: String
    let site: String
    let type: String
    let official: Bool
}

nonisolated struct ReleaseDateList: Decodable {
    let results: [CountryReleaseDates]
}

nonisolated struct CountryReleaseDates: Decodable {
    let countryCode: String
    let releaseDates: [ReleaseDate]

    enum CodingKeys: String, CodingKey {
        case countryCode = "iso31661"
        case releaseDates
    }
}

nonisolated struct ReleaseDate: Decodable {
    let certification: String
    let releaseDate: String
    let type: Int
}

nonisolated let releaseTypeTheatricalLimited = 2
nonisolated let releaseTypeTheatrical = 3
nonisolated let typicalCinemaRunInDays = 42

private let releaseDayLength = 10
private let releaseDayStyle = Date.ISO8601FormatStyle().year().month().day()
private let secondsInDay: TimeInterval = 86_400

nonisolated struct WatchProviderList: Decodable {
    let results: [String: CountryWatchProviders]
}

nonisolated struct CountryWatchProviders: Decodable {
    let link: String
    let flatrate: [WatchProvider]?
    let rent: [WatchProvider]?
    let buy: [WatchProvider]?
}

nonisolated struct WatchProvider: Identifiable, Decodable {
    let providerId: Int
    let providerName: String
    let logoPath: String?

    var id: Int {
        return providerId
    }
}

let emptyMovieDetails = MovieDetails(
    id: 0,
    tagline: "",
    runtime: nil,
    credits: Credits(cast: [], crew: []),
    videos: VideoList(results: []),
    releaseDates: ReleaseDateList(results: []),
    watchProviders: WatchProviderList(results: [:]),
    recommendations: TMDBMoviePage(results: [])
)

let noWatchProviders = CountryWatchProviders(link: "", flatrate: nil, rent: nil, buy: nil)

func formattedRuntime(_ details: MovieDetails) -> String {
    guard let runtime = details.runtime, runtime > 0 else {
        return ""
    }
    let hours = runtime / minutesInHour
    let minutes = runtime % minutesInHour
    if hours == 0 {
        return "\(minutes)m"
    }
    return "\(hours)h \(minutes)m"
}

func directorNames(_ details: MovieDetails) -> String {
    var names: [String] = []
    for member in details.credits.crew where member.job == directorJob {
        if !names.contains(member.name) {
            names.append(member.name)
        }
    }
    return names.joined(separator: ", ")
}

func ageCertification(_ details: MovieDetails, regionCode: String) -> String {
    for country in details.releaseDates.results where country.countryCode == regionCode {
        for releaseDate in country.releaseDates where !releaseDate.certification.isEmpty {
            return releaseDate.certification
        }
    }
    return ""
}

func trailerKey(_ details: MovieDetails) -> String {
    let trailers = details.videos.results.filter { video in
        video.site == trailerSite && video.type == trailerType
    }
    if let officialTrailer = trailers.first(where: { $0.official }) {
        return officialTrailer.key
    }
    return trailers.first?.key ?? ""
}

func trailerURL(_ details: MovieDetails) -> URL? {
    guard hasTrailer(details) else {
        return nil
    }
    return URL(string: youTubeWatchAddress + trailerKey(details))
}

func hasTrailer(_ details: MovieDetails) -> Bool {
    return !trailerKey(details).isEmpty
}

func movieFactsLine(_ movie: Movie, _ details: MovieDetails, regionCode: String) -> String {
    var parts = [yearAndRating(movie)]
    let runtime = formattedRuntime(details)
    if !runtime.isEmpty {
        parts.append(runtime)
    }
    let certification = ageCertification(details, regionCode: regionCode)
    if !certification.isEmpty {
        parts.append(certification)
    }
    return parts.joined(separator: textSeparator)
}

func isInCinemas(_ details: MovieDetails, regionCode: String, today: Date) -> Bool {
    for country in details.releaseDates.results where country.countryCode == regionCode {
        for releaseDate in country.releaseDates where isTheatricalRelease(releaseDate) {
            let days = daysSinceReleaseDay(releaseDate, today: today)
            if days >= 0 && days <= typicalCinemaRunInDays {
                return true
            }
        }
    }
    return false
}

private func isTheatricalRelease(_ releaseDate: ReleaseDate) -> Bool {
    return [releaseTypeTheatricalLimited, releaseTypeTheatrical].contains(releaseDate.type)
}

func daysSinceReleaseDay(_ releaseDate: ReleaseDate, today: Date) -> Int {
    let day = String(releaseDate.releaseDate.prefix(releaseDayLength))
    guard let releasedOn = try? releaseDayStyle.parse(day) else {
        return -1
    }
    let days = Int((today.timeIntervalSince(releasedOn) / secondsInDay).rounded(.down))
    return days < 0 ? -1 : days
}

func watchProviders(_ details: MovieDetails, regionCode: String) -> CountryWatchProviders {
    return details.watchProviders.results[regionCode] ?? noWatchProviders
}

func hasWatchProviders(_ countryProviders: CountryWatchProviders) -> Bool {
    let providerLists = [countryProviders.flatrate, countryProviders.rent, countryProviders.buy]
    return providerLists.contains { providerList in !(providerList ?? []).isEmpty }
}

func profileURL(_ castMember: CastMember) -> URL? {
    let profilePath = castMember.profilePath ?? ""
    if profilePath.isEmpty {
        return nil
    }
    return URL(string: tmdbProfileImageAddress + profilePath)
}

func logoURL(_ provider: WatchProvider) -> URL? {
    let logoPath = provider.logoPath ?? ""
    if logoPath.isEmpty {
        return nil
    }
    return URL(string: tmdbLogoImageAddress + logoPath)
}
