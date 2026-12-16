import Foundation
import SwiftData
import Testing

@testable import MyNextMovie

@MainActor
func makeTestContainer() throws -> ModelContainer {
    let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
    return try ModelContainer(for: Schema(storedModelTypes), configurations: [configuration])
}

@MainActor
struct SavedMovieTests {
    @Test func toggleSavesThenRemoves() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]

        toggleSavedMovie(context, movie, now: Date(timeIntervalSince1970: 0))
        #expect(isMovieSaved(context, movieId: movie.id))

        toggleSavedMovie(context, movie, now: Date(timeIntervalSince1970: 0))
        #expect(!isMovieSaved(context, movieId: movie.id))
    }

    @Test func savedCopyKeepsEveryField() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]

        toggleSavedMovie(context, movie, now: Date(timeIntervalSince1970: 0))
        let savedMovies = fetchSavedMovies(context, movieId: movie.id)

        #expect(moviesFromSaved(savedMovies) == [movie])
    }
}

@MainActor
struct SearchHistoryTests {
    private let start = Date(timeIntervalSince1970: 0)

    private func minutesAfterStart(_ minutes: Double) -> Date {
        return start.addingTimeInterval(60 * minutes)
    }

    @Test func newestSearchComesFirst() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        recordSearch(context, query: "matrix", now: minutesAfterStart(1))
        recordSearch(context, query: "alien", now: minutesAfterStart(2))

        let queries = recentSearches(context).map(\.query)
        #expect(queries == ["alien", "matrix"])
    }

    @Test func repeatedSearchMovesToTop() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        recordSearch(context, query: "matrix", now: minutesAfterStart(1))
        recordSearch(context, query: "alien", now: minutesAfterStart(2))
        recordSearch(context, query: "matrix", now: minutesAfterStart(3))

        let queries = recentSearches(context).map(\.query)
        #expect(queries == ["matrix", "alien"])
    }

    @Test func emptyAndSpacesAreNotRecorded() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        recordSearch(context, query: "", now: minutesAfterStart(1))
        recordSearch(context, query: "   ", now: minutesAfterStart(2))
        recordSearch(context, query: "  dune  ", now: minutesAfterStart(3))

        let queries = recentSearches(context).map(\.query)
        #expect(queries == ["dune"])
    }

    @Test func keepsOnlyRecentSearches() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        for minute in 0..<13 {
            let query = "search \(minute)"
            recordSearch(context, query: query, now: minutesAfterStart(Double(minute)))
        }

        let storedCount = try context.fetchCount(FetchDescriptor<SearchHistoryEntry>())
        let entries = recentSearches(context)
        #expect(storedCount == maxSearchHistoryCount)
        #expect(entries.count == maxSearchHistoryCount)
        #expect(entries.first?.query == "search 12")
    }

    @Test func clearRemovesEverything() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        recordSearch(context, query: "matrix", now: minutesAfterStart(1))
        recordSearch(context, query: "alien", now: minutesAfterStart(2))
        clearSearchHistory(context)

        #expect(recentSearches(context).isEmpty)
    }
}
