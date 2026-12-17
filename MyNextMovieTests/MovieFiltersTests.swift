import Foundation
import Testing

@testable import MyNextMovie

private let testCurrentYear = 2026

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

@MainActor
struct MovieFiltersValidationTests {
    @Test func keepsValidFilters() {
        let filters = makeFilters(
            genreIds: [genreIdComedy, genreIdDrama],
            fromYear: 1990,
            toYear: 1999,
            people: ["Keanu Reeves"],
            keywords: ["time travel"],
            title: "Matrix")

        #expect(validatedFilters(filters, currentYear: testCurrentYear) == filters)
    }

    @Test func dropsUnknownAndRepeatedGenres() {
        let filters = makeFilters(genreIds: [999, genreIdComedy, genreIdComedy, genreIdDrama])

        let checkedFilters = validatedFilters(filters, currentYear: testCurrentYear)

        #expect(checkedFilters.genreIds == [genreIdComedy, genreIdDrama])
    }

    @Test func keepsAtMostThreeOfEach() {
        let filters = makeFilters(
            genreIds: [genreIdComedy, genreIdDrama, genreIdAction, genreIdAdventure],
            people: ["A", "B", "C", "D"],
            keywords: ["one", "two", "three", "four"])

        let checkedFilters = validatedFilters(filters, currentYear: testCurrentYear)

        #expect(checkedFilters.genreIds == [genreIdComedy, genreIdDrama, genreIdAction])
        #expect(checkedFilters.people == ["A", "B", "C"])
        #expect(checkedFilters.keywords == ["one", "two", "three"])
    }

    @Test func dropsYearsOutOfRange() {
        let filters = makeFilters(fromYear: 1500, toYear: 2040)

        let checkedFilters = validatedFilters(filters, currentYear: testCurrentYear)

        #expect(checkedFilters.fromYear == noYear)
        #expect(checkedFilters.toYear == noYear)
    }

    @Test func swapsYearsInWrongOrder() {
        let filters = makeFilters(fromYear: 1999, toYear: 1990)

        let checkedFilters = validatedFilters(filters, currentYear: testCurrentYear)

        #expect(checkedFilters.fromYear == 1990)
        #expect(checkedFilters.toYear == 1999)
    }

    @Test func trimsAndDropsEmptyOrRepeatedNames() {
        let filters = makeFilters(
            people: [" Keanu Reeves ", "", "Keanu Reeves", "   "],
            title: "  Matrix  ")

        let checkedFilters = validatedFilters(filters, currentYear: testCurrentYear)

        #expect(checkedFilters.people == ["Keanu Reeves"])
        #expect(checkedFilters.title == "Matrix")
    }

    @Test func emptyFiltersHaveNoFilter() {
        #expect(hasAnyFilter(noMovieFilters) == false)
    }

    @Test func onlyUnknownGenresLeaveNoFilter() {
        let filters = makeFilters(genreIds: [999])

        let checkedFilters = validatedFilters(filters, currentYear: testCurrentYear)

        #expect(hasAnyFilter(checkedFilters) == false)
    }
}

@MainActor
struct MovieFiltersTextTests {
    @Test func summaryListsEveryFilter() {
        let filters = makeFilters(
            genreIds: [genreIdComedy],
            fromYear: 1990,
            toYear: 1999,
            people: ["Keanu Reeves"],
            keywords: ["time travel"],
            title: "Matrix")

        let summary = filtersSummary(filters)

        #expect(summary == "Comedy · 1990\u{2013}1999 · Keanu Reeves · time travel · Matrix")
    }

    @Test func yearRangeTextCoversEveryCase() {
        #expect(yearRangeText(fromYear: 1990, toYear: 1999) == "1990\u{2013}1999")
        #expect(yearRangeText(fromYear: 1990, toYear: noYear) == "1990 or later")
        #expect(yearRangeText(fromYear: noYear, toYear: 1999) == "up to 1999")
        #expect(yearRangeText(fromYear: noYear, toYear: noYear) == "")
    }

    @Test func decodesAnswerOfTheFunction() throws {
        let answer = """
            {"genreIds": [35], "fromYear": 1990, "toYear": 1999,
             "people": ["Keanu Reeves"], "keywords": [], "title": ""}
            """
        let filters = try JSONDecoder().decode(MovieFilters.self, from: Data(answer.utf8))
        let expectedFilters = makeFilters(
            genreIds: [genreIdComedy], fromYear: 1990, toYear: 1999, people: ["Keanu Reeves"])

        #expect(filters == expectedFilters)
    }

    @Test func errorAnswerShowsItsMessage() {
        let answer = Data(#"{"message": "You can ask 50 times a day. Try again tomorrow."}"#.utf8)

        let message = functionErrorMessage(statusCode: 429, data: answer)

        #expect(message == "You can ask 50 times a day. Try again tomorrow.")
    }
}

@MainActor
struct DiscoverRequestTests {
    @Test func withoutFiltersHasNoParameters() {
        let request = tmdbDiscoverRequest(noMovieFilters, personIds: [], keywordIds: [])

        #expect(request == TMDBRequest(path: tmdbPathDiscoverMovies, parameters: []))
    }

    @Test func anyGenreAndKeywordButEveryPerson() {
        let filters = makeFilters(genreIds: [genreIdComedy, genreIdDrama], keywords: ["a", "b"])

        let request = tmdbDiscoverRequest(
            filters, personIds: [6384, 9340], keywordIds: [4425, 9715])

        #expect(request.parameters.contains(URLQueryItem(name: "with_genres", value: "35|18")))
        #expect(
            request.parameters.contains(URLQueryItem(name: "with_keywords", value: "4425|9715")))
        #expect(request.parameters.contains(URLQueryItem(name: "with_people", value: "6384,9340")))
    }

    @Test func yearsCoverWholeYears() {
        let filters = makeFilters(fromYear: 1990, toYear: 1999)

        let request = tmdbDiscoverRequest(filters, personIds: [], keywordIds: [])
        let firstDay = URLQueryItem(name: "primary_release_date.gte", value: "1990-01-01")
        let lastDay = URLQueryItem(name: "primary_release_date.lte", value: "1999-12-31")

        #expect(request.parameters.contains(firstDay))
        #expect(request.parameters.contains(lastDay))
    }

    @Test func nameSearchSendsTheName() {
        let request = tmdbNameSearchRequest(path: tmdbPathSearchPeople, name: "Keanu Reeves")
        let nameParameter = URLQueryItem(name: "query", value: "Keanu Reeves")

        #expect(request == TMDBRequest(path: tmdbPathSearchPeople, parameters: [nameParameter]))
    }

    @Test func firstIdIsTheBestMatch() throws {
        let answer = Data(#"{"page": 1, "results": [{"id": 6384}, {"id": 1}]}"#.utf8)

        #expect(try decodeFirstTMDBId(answer) == 6384)
    }
}
