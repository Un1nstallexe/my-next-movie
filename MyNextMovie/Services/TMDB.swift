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
