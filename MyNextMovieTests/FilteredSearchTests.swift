import Foundation
import Testing

@testable import MyNextMovie

private let emptyResultsJSON = #"{"page": 1, "results": []}"#

private let matrixSearchJSON = """
    {
      "page": 1,
      "results": [
        {"id": 603, "title": "The Matrix", "overview": "", "release_date": "1999-03-31",
         "poster_path": null, "vote_average": 8.2, "genre_ids": [28]},
        {"id": 2, "title": "Matrix Sequel", "overview": "", "release_date": "2010-01-01",
         "poster_path": null, "vote_average": 6.0, "genre_ids": [28]},
        {"id": 3, "title": "Matrix Comedy", "overview": "", "release_date": "1999-06-01",
         "poster_path": null, "vote_average": 5.0, "genre_ids": [35]}
      ]
    }
    """

@MainActor
private final class FakeTMDB {
    private(set) var requests: [TMDBRequest] = []
    private let answers: [String: String]

    init(answers: [String: String] = [:]) {
        self.answers = answers
    }

    func fetch(_ request: TMDBRequest) async throws -> Data {
        requests.append(request)
        let key = request.parameters.first { $0.name == "query" }?.value ?? request.path
        return Data((answers[key] ?? emptyResultsJSON).utf8)
    }
}

private func idsJSON(_ ids: Int...) -> String {
    let items = ids.map { #"{"id": \#($0)}"# }.joined(separator: ",")
    return #"{"page": 1, "results": ["# + items + "]}"
}

@MainActor
private func makeFilters(
    genreIds: [Int] = [],
    fromYear: Int = noYear,
    toYear: Int = noYear,
    people: [String] = [],
    keywords: [String] = [],
    title: String = ""
) -> MovieFilters {
    return MovieFilters(
        genreIds: genreIds,
        fromYear: fromYear,
        toYear: toYear,
        people: people,
        keywords: keywords,
        title: title)
}

private func titlesOf(_ movies: [Movie]) -> [String] {
    return movies.map { $0.title }
}

@MainActor
struct FilteredSearchTests {
    @Test func namesBecomeIdsInOneDiscoverRequest() async throws {
        let fake = FakeTMDB(answers: [
            "Keanu Reeves": idsJSON(6384),
            "time travel": idsJSON(4425),
        ])
        let filters = makeFilters(
            genreIds: [genreIdComedy, genreIdDrama],
            people: ["Keanu Reeves"],
            keywords: ["time travel"])

        _ = try await searchMoviesByFilters(filters, fetch: fake.fetch)

        let discoverRequests = fake.requests.filter { $0.path == tmdbPathDiscoverMovies }
        #expect(discoverRequests.count == 1)
        let discover = try #require(discoverRequests.first)
        #expect(discover.parameters.contains(URLQueryItem(name: "with_people", value: "6384")))
        #expect(discover.parameters.contains(URLQueryItem(name: "with_keywords", value: "4425")))
        #expect(discover.parameters.contains(URLQueryItem(name: "with_genres", value: "35|18")))
    }

    @Test func looksUpEveryNameAtOnce() async throws {
        let fake = FakeTMDB(answers: [
            "Keanu Reeves": idsJSON(6384),
            "Carrie-Anne Moss": idsJSON(7879),
            "time travel": idsJSON(4425),
        ])
        let filters = makeFilters(
            people: ["Keanu Reeves", "Carrie-Anne Moss"],
            keywords: ["time travel"])

        _ = try await searchMoviesByFilters(filters, fetch: fake.fetch)

        #expect(fake.requests.filter { $0.path == tmdbPathSearchPeople }.count == 2)
        #expect(fake.requests.filter { $0.path == tmdbPathSearchKeywords }.count == 1)
    }

    @Test func unknownPersonFindsNothing() async throws {
        let fake = FakeTMDB()
        let filters = makeFilters(genreIds: [genreIdAction], people: ["Nobody Known"])

        let foundMovies = try await searchMoviesByFilters(filters, fetch: fake.fetch)

        #expect(foundMovies.isEmpty)
        #expect(fake.requests.count == 1)
    }

    @Test func onlyUnknownKeywordsFindNothing() async throws {
        let fake = FakeTMDB()
        let filters = makeFilters(keywords: ["zzz"])

        let foundMovies = try await searchMoviesByFilters(filters, fetch: fake.fetch)

        #expect(foundMovies.isEmpty)
        #expect(fake.requests.count == 1)
    }

    @Test func unknownKeywordNextToGenreStillSearches() async throws {
        let fake = FakeTMDB()
        let filters = makeFilters(genreIds: [genreIdComedy], keywords: ["zzz"])

        _ = try await searchMoviesByFilters(filters, fetch: fake.fetch)

        let discover = try #require(
            fake.requests.first { $0.path == tmdbPathDiscoverMovies })
        #expect(discover.parameters.contains(URLQueryItem(name: "with_genres", value: "35")))
        #expect(!discover.parameters.contains { $0.name == "with_keywords" })
    }

    @Test func titleSearchKeepsYearsAndGenres() async throws {
        let fake = FakeTMDB(answers: ["Matrix": matrixSearchJSON])
        let filters = makeFilters(
            genreIds: [genreIdAction], fromYear: 1990, toYear: 1999, title: "Matrix")

        let foundMovies = try await searchMoviesByFilters(filters, fetch: fake.fetch)

        #expect(fake.requests.count == 1)
        #expect(fake.requests.first?.path == tmdbSearchPath)
        #expect(titlesOf(foundMovies) == ["The Matrix"])
    }
}

@MainActor
struct MoviesMatchingFiltersTests {
    @Test func withoutGenresAndYearsAllMatch() {
        #expect(moviesMatchingFilters(testMovies, noMovieFilters) == testMovies)
    }

    @Test func anyOfTheGenresMatches() {
        let filters = makeFilters(genreIds: [genreIdAnimation, genreIdComedy])

        let foundMovies = moviesMatchingFilters(testMovies, filters)

        #expect(titlesOf(foundMovies) == ["Spirited Away", "Knives Out"])
    }

    @Test func movieWithoutYearDoesNotMatchYears() {
        let undatedMovie = Movie(
            id: 1,
            title: "Undated",
            overview: "",
            releaseDate: "",
            posterPath: nil,
            voteAverage: 0,
            genreIds: []
        )
        let filters = makeFilters(fromYear: 1900)

        #expect(moviesMatchingFilters([undatedMovie], filters).isEmpty)
    }

    @Test func yearsIncludeBothEnds() {
        let filters = makeFilters(fromYear: 1994, toYear: 1999)

        let foundMovies = moviesMatchingFilters(testMovies, filters)

        #expect(titlesOf(foundMovies) == ["The Matrix", "Pulp Fiction", "Titanic"])
    }
}
