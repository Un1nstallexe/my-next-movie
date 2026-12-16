import Foundation
import Testing

@testable import MyNextMovie

private let matrixDetailsJSON = """
    {
      "id": 603,
      "tagline": "Believe the unbelievable.",
      "runtime": 136,
      "credits": {
        "cast": [
          {"id": 6384, "name": "Keanu Reeves", "character": "Neo", "profile_path": "/8RZL.jpg"},
          {"id": 2975, "name": "Carrie-Anne Moss", "character": "Trinity", "profile_path": null}
        ],
        "crew": [
          {"id": 9340, "name": "Lana Wachowski", "job": "Director"},
          {"id": 9341, "name": "Lilly Wachowski", "job": "Director"},
          {"id": 9340, "name": "Lana Wachowski", "job": "Director"}
        ]
      },
      "videos": {
        "results": [
          {"key": "abc123xyz", "site": "YouTube", "type": "Trailer", "official": false},
          {"key": "vKQi3bBA1y8", "site": "YouTube", "type": "Trailer", "official": true}
        ]
      },
      "release_dates": {
        "results": [
          {"iso_3166_1": "PL", "release_dates": [{"certification": "", "release_date": "1999-03-31T00:00:00.000Z", "type": 3}, {"certification": "16", "release_date": "1999-03-31T00:00:00.000Z", "type": 3}]},
          {"iso_3166_1": "US", "release_dates": [{"certification": "R", "release_date": "1999-03-31T00:00:00.000Z", "type": 3}]}
        ]
      },
      "watch/providers": {
        "results": {
          "PL": {
            "link": "https://www.themoviedb.org/movie/603-the-matrix/watch?locale=PL",
            "flatrate": [
              {"provider_id": 119, "provider_name": "Amazon Prime Video", "logo_path": "/gMZd.png"}
            ],
            "rent": [
              {"provider_id": 2, "provider_name": "Apple TV", "logo_path": null}
            ]
          }
        }
      },
      "recommendations": {
        "page": 1,
        "results": [
          {"id": 27205, "title": "Inception", "overview": "A thief who steals secrets from dreams.", "release_date": "2010-07-15", "poster_path": null, "vote_average": 8.4, "genre_ids": [28, 878, 12]}
        ]
      }
    }
    """

private let announcedMovieDetailsJSON = """
    {
      "id": 1000,
      "tagline": "",
      "runtime": null,
      "credits": {"cast": [], "crew": []},
      "videos": {"results": []},
      "release_dates": {"results": []},
      "watch/providers": {"results": {}},
      "recommendations": {"results": []}
    }
    """

@MainActor
struct MovieDetailsDecodingTests {
    @Test func decodesTaglineAndRuntime() throws {
        let details = try decodeTMDBMovieDetails(Data(matrixDetailsJSON.utf8))
        #expect(details.id == 603)
        #expect(details.tagline == "Believe the unbelievable.")
        #expect(details.runtime == 136)
    }

    @Test func decodesCastWithAndWithoutPhoto() throws {
        let details = try decodeTMDBMovieDetails(Data(matrixDetailsJSON.utf8))
        let cast = details.credits.cast
        #expect(cast.count == 2)
        #expect(cast.first?.profilePath == "/8RZL.jpg")
        #expect(cast.last?.profilePath == nil)
    }

    @Test func decodesWatchProvidersUnderSlashKey() throws {
        let details = try decodeTMDBMovieDetails(Data(matrixDetailsJSON.utf8))
        let polandProviders = try #require(details.watchProviders.results["PL"])
        #expect(polandProviders.flatrate != nil)
        #expect(polandProviders.rent != nil)
        #expect(polandProviders.buy == nil)
    }

    @Test func decodesCountryCodeOfReleaseDates() throws {
        let details = try decodeTMDBMovieDetails(Data(matrixDetailsJSON.utf8))
        let country = try #require(details.releaseDates.results.first)
        #expect(country.countryCode == "PL")
    }

    @Test func decodesRecommendationsAsMovies() throws {
        let details = try decodeTMDBMovieDetails(Data(matrixDetailsJSON.utf8))
        let recommended: Movie = try #require(details.recommendations.results.first)
        #expect(recommended.id == 27205)
        #expect(recommended.title == "Inception")
    }

    @Test func decodesAnnouncedMovieWithoutRuntime() throws {
        let details = try decodeTMDBMovieDetails(Data(announcedMovieDetailsJSON.utf8))
        #expect(details.runtime == nil)
        #expect(formattedRuntime(details).isEmpty)
        #expect(!hasWatchProviders(watchProviders(details, regionCode: "PL")))
    }
}

@MainActor
struct MovieDetailsTests {
    @Test func runtimeInHoursAndMinutes() {
        #expect(formattedRuntime(makeMovieDetails(runtime: 136)) == "2h 16m")
        #expect(formattedRuntime(makeMovieDetails(runtime: 120)) == "2h 0m")
    }

    @Test func runtimeUnderAnHourHasOnlyMinutes() {
        #expect(formattedRuntime(makeMovieDetails(runtime: 45)) == "45m")
    }

    @Test func runtimeIsEmptyWhenUnknown() {
        #expect(formattedRuntime(makeMovieDetails(runtime: nil)).isEmpty)
        #expect(formattedRuntime(makeMovieDetails(runtime: 0)).isEmpty)
    }

    @Test func directorsAreListedOnceEach() {
        let details = makeMovieDetails(crew: [
            CrewMember(id: 9340, name: "Lana Wachowski", job: "Director"),
            CrewMember(id: 9341, name: "Lilly Wachowski", job: "Director"),
            CrewMember(id: 9340, name: "Lana Wachowski", job: "Director"),
        ])
        #expect(directorNames(details) == "Lana Wachowski, Lilly Wachowski")
    }

    @Test func directorsAreEmptyWithoutDirector() {
        let details = makeMovieDetails(crew: [
            CrewMember(id: 1, name: "Someone", job: "Writer")
        ])
        #expect(directorNames(details).isEmpty)
    }

    @Test func certificationSkipsEmptyOnes() {
        let polandReleases = CountryReleaseDates(
            countryCode: "PL",
            releaseDates: [
                ReleaseDate(certification: "", releaseDate: "1999-03-31", type: 3),
                ReleaseDate(certification: "16", releaseDate: "1999-03-31", type: 3),
            ])
        let americanReleases = CountryReleaseDates(
            countryCode: "US",
            releaseDates: [ReleaseDate(certification: "R", releaseDate: "1999-03-31", type: 3)])
        let details = makeMovieDetails(releaseDates: [polandReleases, americanReleases])
        #expect(ageCertification(details, regionCode: "PL") == "16")
        #expect(ageCertification(details, regionCode: "US") == "R")
    }

    @Test func certificationIsEmptyForOtherCountry() {
        let details = makeMovieDetails(releaseDates: [
            CountryReleaseDates(
                countryCode: "US",
                releaseDates: [ReleaseDate(certification: "R", releaseDate: "1999-03-31", type: 3)]
            )
        ])
        #expect(ageCertification(details, regionCode: "DE").isEmpty)
    }

    @Test func officialTrailerWins() {
        let details = makeMovieDetails(videos: [
            Video(key: "unofficial", site: "YouTube", type: "Trailer", official: false),
            Video(key: "official", site: "YouTube", type: "Trailer", official: true),
        ])
        #expect(trailerKey(details) == "official")
    }

    @Test func unofficialTrailerWhenNoOfficial() {
        let details = makeMovieDetails(videos: [
            Video(key: "unofficial", site: "YouTube", type: "Trailer", official: false)
        ])
        #expect(trailerKey(details) == "unofficial")
    }

    @Test func trailerOnOtherSiteIsSkipped() {
        let details = makeMovieDetails(videos: [
            Video(key: "vimeoKey", site: "Vimeo", type: "Trailer", official: true)
        ])
        #expect(trailerKey(details).isEmpty)
    }

    @Test func trailerURLPointsToYouTube() {
        let details = makeMovieDetails(videos: [
            Video(key: "abc123", site: "YouTube", type: "Trailer", official: true)
        ])
        #expect(trailerURL(details) == URL(string: "https://www.youtube.com/watch?v=abc123"))
    }

    @Test func factsLineAddsRuntimeAndCertification() {
        let movie = makeMovie(releaseDate: "1999-03-31", voteAverage: 8.2)
        let polandReleases = CountryReleaseDates(
            countryCode: "PL",
            releaseDates: [ReleaseDate(certification: "16", releaseDate: "1999-03-31", type: 3)]
        )
        let details = makeMovieDetails(runtime: 136, releaseDates: [polandReleases])
        #expect(movieFactsLine(movie, details, regionCode: "PL") == "1999 · ★ 8.2 · 2h 16m · 16")
    }

    @Test func factsLineBeforeDetailsLoad() {
        let movie = makeMovie(releaseDate: "1999-03-31", voteAverage: 8.2)
        #expect(movieFactsLine(movie, emptyMovieDetails, regionCode: "PL") == "1999 · ★ 8.2")
    }

    @Test func profileURLIsNilWithoutPhoto() {
        let withoutPhoto = CastMember(id: 1, name: "A", character: "B", profilePath: nil)
        let withPhoto = CastMember(id: 2, name: "C", character: "D", profilePath: "/photo.jpg")
        #expect(profileURL(withoutPhoto) == nil)
        #expect(profileURL(withPhoto) == URL(string: "https://image.tmdb.org/t/p/w185/photo.jpg"))
    }
}

@MainActor
struct InCinemasTests {
    private let today = Date(timeIntervalSince1970: 1_793_923_200)

    @Test func recentCinemaPremiereIsInCinemas() {
        let details = makeReleasedMovie(releaseDate: "2026-10-17T00:00:00.000Z", type: 3)
        #expect(isInCinemas(details, regionCode: "PL", today: today))
    }

    @Test func limitedReleaseCountsToo() {
        let details = makeReleasedMovie(releaseDate: "2026-10-01T00:00:00.000Z", type: 2)
        #expect(isInCinemas(details, regionCode: "PL", today: today))
    }

    @Test func oldPremiereIsNotInCinemas() {
        let details = makeReleasedMovie(releaseDate: "2026-09-01T00:00:00.000Z", type: 3)
        #expect(!isInCinemas(details, regionCode: "PL", today: today))
    }

    @Test func futurePremiereIsNotInCinemasYet() {
        let details = makeReleasedMovie(releaseDate: "2026-12-01T00:00:00.000Z", type: 3)
        #expect(!isInCinemas(details, regionCode: "PL", today: today))
    }

    @Test func digitalReleaseIsNotCinema() {
        let details = makeReleasedMovie(releaseDate: "2026-10-17T00:00:00.000Z", type: 4)
        #expect(!isInCinemas(details, regionCode: "PL", today: today))
    }

    @Test func premiereInAnotherCountryDoesNotCount() {
        let details = makeReleasedMovie(
            countryCode: "US", releaseDate: "2026-10-17T00:00:00.000Z", type: 3)
        #expect(!isInCinemas(details, regionCode: "PL", today: today))
    }

    @Test func unreadableDateIsNotInCinemas() {
        let details = makeReleasedMovie(releaseDate: "not a date", type: 3)
        #expect(!isInCinemas(details, regionCode: "PL", today: today))
    }
}

private func makeReleasedMovie(
    countryCode: String = "PL", releaseDate: String, type: Int
) -> MovieDetails {
    return makeMovieDetails(releaseDates: [
        CountryReleaseDates(
            countryCode: countryCode,
            releaseDates: [ReleaseDate(certification: "", releaseDate: releaseDate, type: type)]
        )
    ])
}

private func makeMovieDetails(
    runtime: Int? = nil,
    crew: [CrewMember] = [],
    releaseDates: [CountryReleaseDates] = [],
    videos: [Video] = []
) -> MovieDetails {
    return MovieDetails(
        id: 1,
        tagline: "",
        runtime: runtime,
        credits: Credits(cast: [], crew: crew),
        videos: VideoList(results: videos),
        releaseDates: ReleaseDateList(results: releaseDates),
        watchProviders: WatchProviderList(results: [:]),
        recommendations: TMDBMoviePage(results: [])
    )
}
