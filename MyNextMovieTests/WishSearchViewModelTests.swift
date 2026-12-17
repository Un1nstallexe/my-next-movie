import Testing

@testable import MyNextMovie

private let testYear = 2026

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
struct WishSearchViewModelTests {
    @Test func searchesWithTheFiltersOfTheModel() async {
        let parsedFilters = makeFilters(
            genreIds: [genreIdComedy], fromYear: 1990, toYear: 1999, people: ["Keanu Reeves"])
        var receivedFilters = noMovieFilters
        let viewModel = WishSearchViewModel(
            parseWish: { _ in parsedFilters },
            searchByFilters: { filters in
                receivedFilters = filters
                return [testMovies[0]]
            },
            searchByText: { _, _ in [] },
            currentYear: testYear)
        viewModel.wish = "something light with Keanu from the 90s"

        await viewModel.search()

        #expect(receivedFilters == parsedFilters)
        #expect(viewModel.filters == parsedFilters)
        #expect(viewModel.movies == [testMovies[0]])
        #expect(viewModel.state == .loaded)
        #expect(viewModel.isPlainSearch == false)
    }

    @Test func checksTheModelAnswerBeforeSearching() async {
        var receivedFilters = noMovieFilters
        let viewModel = WishSearchViewModel(
            parseWish: { _ in
                makeFilters(genreIds: [999, genreIdComedy], fromYear: 1500, toYear: 2040)
            },
            searchByFilters: { filters in
                receivedFilters = filters
                return []
            },
            searchByText: { _, _ in [] },
            currentYear: testYear)
        viewModel.wish = "funny movie"

        await viewModel.search()

        #expect(receivedFilters == makeFilters(genreIds: [genreIdComedy]))
    }

    @Test func fallsBackToTextSearchWhenTheModelFails() async {
        var usedFilterSearch = false
        var receivedQuery = ""
        var receivedGenreId = genreIdAction
        let viewModel = WishSearchViewModel(
            parseWish: { _ in throw NoConnection() },
            searchByFilters: { _ in
                usedFilterSearch = true
                return []
            },
            searchByText: { query, genreId in
                receivedQuery = query
                receivedGenreId = genreId
                return [testMovies[0]]
            },
            currentYear: testYear)
        viewModel.wish = "matrix"

        await viewModel.search()

        #expect(usedFilterSearch == false)
        #expect(receivedQuery == "matrix")
        #expect(receivedGenreId == noGenreId)
        #expect(viewModel.isPlainSearch)
        #expect(viewModel.plainSearchReason == "No connection")
        #expect(viewModel.state == .loaded)
    }

    @Test func fallsBackToTextSearchWithoutFilters() async {
        var usedTextSearch = false
        let viewModel = WishSearchViewModel(
            parseWish: { _ in noMovieFilters },
            searchByFilters: { _ in [] },
            searchByText: { _, _ in
                usedTextSearch = true
                return []
            },
            currentYear: testYear)
        viewModel.wish = "hello"

        await viewModel.search()

        #expect(usedTextSearch)
        #expect(viewModel.isPlainSearch)
    }

    @Test func showsErrorWhenTheMovieSearchFails() async {
        let viewModel = WishSearchViewModel(
            parseWish: { _ in makeFilters(genreIds: [genreIdComedy]) },
            searchByFilters: { _ in throw NoConnection() },
            searchByText: { _, _ in [] },
            currentYear: testYear)
        viewModel.wish = "funny movie"

        await viewModel.search()

        #expect(viewModel.state == .failed)
        #expect(viewModel.errorMessage == "No connection")
    }

    @Test func emptyWishDoesNothing() async {
        var askedModel = false
        let viewModel = WishSearchViewModel(
            parseWish: { _ in
                askedModel = true
                return noMovieFilters
            },
            searchByFilters: { _ in [] },
            searchByText: { _, _ in [] },
            currentYear: testYear)
        viewModel.wish = " \n  "

        await viewModel.search()

        #expect(askedModel == false)
        #expect(viewModel.state == .idle)
        #expect(viewModel.canSearch == false)
    }

    @Test func nextSearchForgetsThePlainSearchReason() async {
        var isFirstSearch = true
        let viewModel = WishSearchViewModel(
            parseWish: { _ in
                let answer = isFirstSearch ? noMovieFilters : makeFilters(genreIds: [genreIdComedy])
                isFirstSearch = false
                return answer
            },
            searchByFilters: { _ in [] },
            searchByText: { _, _ in [] },
            currentYear: testYear)
        viewModel.wish = "matrix"

        await viewModel.search()
        #expect(viewModel.isPlainSearch)

        await viewModel.search()
        #expect(viewModel.isPlainSearch == false)
    }
}
