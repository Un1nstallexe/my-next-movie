import Foundation
import Testing

@testable import MyNextMovie

private let matrixSearchJSON = """
    {
      "page": 1,
      "results": [
        {
          "id": 603,
          "title": "The Matrix",
          "overview": "A hacker learns that the world is a simulation.",
          "release_date": "1999-03-31",
          "poster_path": "/f89U3ADr1oiB1s9GkdPOEpXUk5H.jpg",
          "vote_average": 8.2,
          "genre_ids": [28, 878]
        }
      ]
    }
    """

private let movieWithoutPosterJSON = """
    {
      "page": 1,
      "results": [
        {
          "id": 603,
          "title": "The Matrix",
          "overview": "",
          "release_date": "1999-03-31",
          "poster_path": null,
          "vote_average": 8.2,
          "genre_ids": []
        }
      ]
    }
    """

@MainActor
struct TMDBTests {
    @Test func decodesSnakeCaseKeys() throws {
        let movies = try decodeTMDBMovies(Data(matrixSearchJSON.utf8))
        let movie = try #require(movies.first)
        #expect(movie.releaseDate == "1999-03-31")
        #expect(movie.posterPath == "/f89U3ADr1oiB1s9GkdPOEpXUk5H.jpg")
        #expect(movie.voteAverage == 8.2)
        #expect(movie.genreIds == [28, 878])
    }

    @Test func decodesMissingPosterAsNil() throws {
        let movies = try decodeTMDBMovies(Data(movieWithoutPosterJSON.utf8))
        let movie = try #require(movies.first)
        #expect(movie.posterPath == nil)
    }

    @Test func decodingFailsForOtherJSON() {
        #expect(throws: DecodingError.self) {
            _ = try decodeTMDBMovies(Data(#"{"status_code": 7}"#.utf8))
        }
    }

    @Test func popularURLHasAPIKey() throws {
        let address = try #require(tmdbPopularURL(apiKey: "test-key"))
        let expectedAddress = "https://api.themoviedb.org/3/movie/popular?api_key=test-key"
        #expect(address.absoluteString == expectedAddress)
    }

    @Test func searchWithTextUsesSearchEndpoint() throws {
        let searchURL = try #require(
            tmdbSearchURL(query: "matrix", genreId: genreIdAction, apiKey: "test-key"))
        let matrixQuery = URLQueryItem(name: "query", value: "matrix")
        #expect(searchURL.path() == "/3/search/movie")
        #expect(queryItemsOf(searchURL).contains(matrixQuery))
    }

    @Test func searchWithGenreOnlyUsesDiscoverEndpoint() throws {
        let discoverURL = try #require(
            tmdbSearchURL(query: "", genreId: genreIdAnimation, apiKey: "test-key"))
        let animationGenre = URLQueryItem(name: "with_genres", value: String(genreIdAnimation))
        #expect(discoverURL.path() == "/3/discover/movie")
        #expect(queryItemsOf(discoverURL).contains(animationGenre))
    }

    @Test func searchTextIsPercentEncoded() throws {
        let searchURL = try #require(
            tmdbSearchURL(query: "pan tadeusz", genreId: noGenreId, apiKey: "test-key"))
        #expect(searchURL.absoluteString.contains("query=pan%20tadeusz"))
    }

    @Test func detailsURLAppendsEveryPart() throws {
        let detailsURL = try #require(tmdbMovieDetailsURL(movieId: 603, apiKey: "test-key"))
        let appendedParts = "credits,videos,release_dates,watch/providers,recommendations"
        let appendQuery = URLQueryItem(name: "append_to_response", value: appendedParts)
        #expect(detailsURL.path() == "/3/movie/603")
        #expect(queryItemsOf(detailsURL).contains(appendQuery))
    }

    @Test func okResponsePasses() throws {
        let response = try makeResponse(statusCode: 200)
        try checkTMDBResponse(response)
    }

    @Test func unauthorizedResponseMentionsAPIKey() throws {
        let response = try makeResponse(statusCode: 401)
        let thrownError = #expect(throws: TMDBError.self) { try checkTMDBResponse(response) }
        #expect(thrownError?.message.contains("API key") == true)
    }

    @Test func otherErrorResponseShowsStatus() throws {
        let response = try makeResponse(statusCode: 404)
        let thrownError = #expect(throws: TMDBError.self) { try checkTMDBResponse(response) }
        #expect(thrownError?.message.contains("404") == true)
    }
}

@MainActor
private func makeResponse(statusCode: Int) throws -> HTTPURLResponse {
    let address = try #require(tmdbPopularURL(apiKey: "test-key"))
    return try #require(
        HTTPURLResponse(url: address, statusCode: statusCode, httpVersion: nil, headerFields: nil))
}

private func queryItemsOf(_ address: URL) -> [URLQueryItem] {
    return URLComponents(url: address, resolvingAgainstBaseURL: false)?.queryItems ?? []
}
