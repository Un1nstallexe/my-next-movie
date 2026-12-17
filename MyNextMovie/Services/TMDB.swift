import Foundation
import SwiftData

let tmdbScheme = "https"
let tmdbHost = "api.themoviedb.org"
let tmdbPopularPath = "/3/movie/popular"
let tmdbSearchPath = "/3/search/movie"
let tmdbDiscoverPath = "/3/discover/movie"
let tmdbMoviePath = "/3/movie/"
let tmdbAPIKeyParameter = "api_key"
let tmdbQueryParameter = "query"
let tmdbWithGenresParameter = "with_genres"
let tmdbAppendToResponseParameter = "append_to_response"
let tmdbAppendedDetailParts = "credits,videos,release_dates,watch/providers,recommendations"
let tmdbWithKeywordsParameter = "with_keywords"
let tmdbWithPeopleParameter = "with_people"
let tmdbReleasedFromParameter = "primary_release_date.gte"
let tmdbReleasedToParameter = "primary_release_date.lte"
let tmdbPathDiscoverMovies = "/3/discover/movie"
let tmdbPathSearchPeople = "/3/search/person"
let tmdbPathSearchKeywords = "/3/search/keyword"
let noTMDBId = 0

let popularCacheKey = "popular"
let movieCacheKeyPrefix = "movie/"

let httpStatusOK = 200
let httpStatusUnauthorized = 401

let missingTMDBAPIKeyMessage = "Missing TMDB API key. Add it to Config/Secrets.xcconfig."
let invalidTMDBAPIKeyMessage = "Invalid TMDB API key. Check Config/Secrets.xcconfig."
let invalidTMDBAddressMessage = "Could not build the TMDB address."

nonisolated struct TMDBMoviePage: Decodable {
    let results: [Movie]
}

nonisolated struct TMDBError: LocalizedError {
    let message: String

    var errorDescription: String? {
        return message
    }
}

nonisolated struct TMDBRequest: Equatable {
    let path: String
    let parameters: [URLQueryItem]
}

typealias TMDBFetch =
    @MainActor (_ request: TMDBRequest) async throws -> Data

nonisolated struct TMDBIdItem: Decodable {
    let id: Int
}

nonisolated struct TMDBIdPage: Decodable {
    let results: [TMDBIdItem]
}

func tmdbURL(path: String, parameters: [URLQueryItem], apiKey: String) -> URL? {
    var components = URLComponents()
    components.scheme = tmdbScheme
    components.host = tmdbHost
    components.path = path
    components.queryItems = [URLQueryItem(name: tmdbAPIKeyParameter, value: apiKey)] + parameters
    return components.url
}

func tmdbPopularURL(apiKey: String) -> URL? {
    return tmdbURL(path: tmdbPopularPath, parameters: [], apiKey: apiKey)
}

func tmdbSearchURL(query: String, genreId: Int, apiKey: String) -> URL? {
    if query.isEmpty {
        let genreParameter = URLQueryItem(name: tmdbWithGenresParameter, value: String(genreId))
        return tmdbURL(path: tmdbDiscoverPath, parameters: [genreParameter], apiKey: apiKey)
    }
    let queryParameter = URLQueryItem(name: tmdbQueryParameter, value: query)
    return tmdbURL(path: tmdbSearchPath, parameters: [queryParameter], apiKey: apiKey)
}

func tmdbMovieDetailsURL(movieId: Int, apiKey: String) -> URL? {
    let appendParameter = URLQueryItem(
        name: tmdbAppendToResponseParameter,
        value: tmdbAppendedDetailParts
    )
    return tmdbURL(
        path: tmdbMoviePath + String(movieId),
        parameters: [appendParameter],
        apiKey: apiKey
    )
}

func decodeTMDBMovies(_ data: Data) throws -> [Movie] {
    let page = try decodeTMDB(TMDBMoviePage.self, data)
    return page.results
}

func decodeTMDBMovieDetails(_ data: Data) throws -> MovieDetails {
    return try decodeTMDB(MovieDetails.self, data)
}

func checkTMDBResponse(_ response: URLResponse) throws {
    guard let httpResponse = response as? HTTPURLResponse else {
        return
    }
    if httpResponse.statusCode == httpStatusOK {
        return
    }
    if httpResponse.statusCode == httpStatusUnauthorized {
        throw TMDBError(message: invalidTMDBAPIKeyMessage)
    }
    throw TMDBError(message: "TMDB request failed with status \(httpResponse.statusCode).")
}

func fetchPopularMovies() async throws -> [Movie] {
    let apiKey = try requireTMDBAPIKey()
    let data = try await fetchTMDBData(tmdbPopularURL(apiKey: apiKey))
    return try decodeTMDBMovies(data)
}

func searchTMDBMovies(query: String, genreId: Int) async throws -> [Movie] {
    let apiKey = try requireTMDBAPIKey()
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)
    let address = tmdbSearchURL(query: trimmedQuery, genreId: genreId, apiKey: apiKey)
    let data = try await fetchTMDBData(address)
    let movies = try decodeTMDBMovies(data)
    return filterMovies(movies, query: "", genreId: genreId)
}

func searchTMDBMoviesByFilters(_ filters: MovieFilters) async throws -> [Movie] {
    return try await searchMoviesByFilters(filters, fetch: fetchTMDBRequest)
}

func fetchTMDBRequest(_ request: TMDBRequest) async throws -> Data {
    let apiKey = try requireTMDBAPIKey()
    let address = tmdbURL(path: request.path, parameters: request.parameters, apiKey: apiKey)
    return try await fetchTMDBData(address)
}

func searchMoviesByFilters(
    _ filters: MovieFilters, fetch: @escaping TMDBFetch
) async throws -> [Movie] {
    if !filters.title.isEmpty {
        let data = try await fetch(tmdbNameSearchRequest(path: tmdbSearchPath, name: filters.title))
        return moviesMatchingFilters(try decodeTMDBMovies(data), filters)
    }
    async let personIds = firstTMDBIds(
        for: filters.people, path: tmdbPathSearchPeople, fetch: fetch)
    async let keywordIds = firstTMDBIds(
        for: filters.keywords, path: tmdbPathSearchKeywords, fetch: fetch)
    let foundPersonIds = try await personIds
    if foundPersonIds.contains(noTMDBId) {
        return []
    }
    let foundKeywordIds = (try await keywordIds).filter { $0 != noTMDBId }
    let request = tmdbDiscoverRequest(
        filters, personIds: foundPersonIds, keywordIds: foundKeywordIds)
    if request.parameters.isEmpty {
        return []
    }
    let data = try await fetch(request)
    return try decodeTMDBMovies(data)
}

private func firstTMDBIds(
    for names: [String], path: String, fetch: @escaping TMDBFetch
) async throws -> [Int] {
    let requests = names.map { tmdbNameSearchRequest(path: path, name: $0) }
    let answers = try await withThrowingTaskGroup(of: (Int, Data).self) { group in
        for (position, request) in requests.enumerated() {
            group.addTask {
                return (position, try await fetch(request))
            }
        }
        var answers = [Data](repeating: Data(), count: requests.count)
        for try await (position, data) in group {
            answers[position] = data
        }
        return answers
    }
    return try answers.map { try decodeFirstTMDBId($0) }
}

func tmdbDiscoverRequest(
    _ filters: MovieFilters, personIds: [Int], keywordIds: [Int]
) -> TMDBRequest {
    var parameters: [URLQueryItem] = []
    if !filters.genreIds.isEmpty {
        let genres = filters.genreIds.map(String.init).joined(separator: "|")
        parameters.append(URLQueryItem(name: tmdbWithGenresParameter, value: genres))
    }
    if !keywordIds.isEmpty {
        let keywords = keywordIds.map(String.init).joined(separator: "|")
        parameters.append(URLQueryItem(name: tmdbWithKeywordsParameter, value: keywords))
    }
    if !personIds.isEmpty {
        let people = personIds.map(String.init).joined(separator: ",")
        parameters.append(URLQueryItem(name: tmdbWithPeopleParameter, value: people))
    }
    if filters.fromYear != noYear {
        let firstDay = String(filters.fromYear) + "-01-01"
        parameters.append(URLQueryItem(name: tmdbReleasedFromParameter, value: firstDay))
    }
    if filters.toYear != noYear {
        let lastDay = String(filters.toYear) + "-12-31"
        parameters.append(URLQueryItem(name: tmdbReleasedToParameter, value: lastDay))
    }
    return TMDBRequest(path: tmdbPathDiscoverMovies, parameters: parameters)
}

func tmdbNameSearchRequest(path: String, name: String) -> TMDBRequest {
    let nameParameter = URLQueryItem(name: tmdbQueryParameter, value: name)
    return TMDBRequest(path: path, parameters: [nameParameter])
}

func decodeFirstTMDBId(_ data: Data) throws -> Int {
    let page = try decodeTMDB(TMDBIdPage.self, data)
    return page.results.first?.id ?? noTMDBId
}

func fetchMovieDetails(movieId: Int) async throws -> MovieDetails {
    let apiKey = try requireTMDBAPIKey()
    let data = try await fetchTMDBData(tmdbMovieDetailsURL(movieId: movieId, apiKey: apiKey))
    return try decodeTMDBMovieDetails(data)
}

func loadPopularMovies(cache: ModelContext) async throws -> [Movie] {
    let apiKey = try requireTMDBAPIKey()
    let data = try await fetchWithCacheFallback(cache, key: popularCacheKey) {
        try await fetchTMDBData(tmdbPopularURL(apiKey: apiKey))
    }
    return try decodeTMDBMovies(data)
}

func loadTMDBMovieDetails(movieId: Int, cache: ModelContext) async throws -> MovieDetails {
    let apiKey = try requireTMDBAPIKey()
    let key = movieCacheKeyPrefix + String(movieId)
    let data = try await fetchWithCacheFallback(cache, key: key) {
        try await fetchTMDBData(tmdbMovieDetailsURL(movieId: movieId, apiKey: apiKey))
    }
    return try decodeTMDBMovieDetails(data)
}

private func requireTMDBAPIKey() throws -> String {
    let apiKey = tmdbAPIKey()
    if apiKey.isEmpty {
        throw TMDBError(message: missingTMDBAPIKeyMessage)
    }
    return apiKey
}

private func fetchTMDBData(_ address: URL?) async throws -> Data {
    guard let address else {
        throw TMDBError(message: invalidTMDBAddressMessage)
    }
    let (data, response) = try await URLSession.shared.data(from: address)
    try checkTMDBResponse(response)
    return data
}

private func decodeTMDB<Value: Decodable>(_ type: Value.Type, _ data: Data) throws -> Value {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return try decoder.decode(type, from: data)
}
