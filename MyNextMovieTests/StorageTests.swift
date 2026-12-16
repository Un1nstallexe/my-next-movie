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

    @Test func removingMovieTheAccountHasLeavesAMark() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]

        context.insert(
            SavedMovie(movie: movie, savedAt: Date(timeIntervalSince1970: 0), isInCloud: true))
        toggleSavedMovie(context, movie, now: Date(timeIntervalSince1970: 0))

        let marks = try context.fetch(FetchDescriptor<RemovedSavedMovie>())
        #expect(marks.map(\.movieId) == [movie.id])
    }

    @Test func removingMovieOnlyOnDeviceLeavesNoMark() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let movie = testMovies[0]

        toggleSavedMovie(context, movie, now: Date(timeIntervalSince1970: 0))
        toggleSavedMovie(context, movie, now: Date(timeIntervalSince1970: 0))

        #expect(try context.fetchCount(FetchDescriptor<RemovedSavedMovie>()) == 0)
    }

    @Test func clearRemovesMoviesAndMarks() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        context.insert(
            SavedMovie(
                movie: testMovies[0], savedAt: Date(timeIntervalSince1970: 0), isInCloud: true))
        context.insert(
            SavedMovie(
                movie: testMovies[1], savedAt: Date(timeIntervalSince1970: 0), isInCloud: false))
        context.insert(RemovedSavedMovie(movieId: testMovies[2].id))
        clearSavedMovies(context)

        #expect(try context.fetchCount(FetchDescriptor<SavedMovie>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<RemovedSavedMovie>()) == 0)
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

@MainActor
struct ResponseCacheTests {
    @Test func missingKeyGivesEmptyData() throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        #expect(cachedResponseData(context, key: "missing").isEmpty)
    }

    @Test func storingAgainReplacesData() throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let now = Date(timeIntervalSince1970: 0)

        storeCachedResponse(context, key: "popular", data: Data([1]), now: now)
        storeCachedResponse(context, key: "popular", data: Data([2]), now: now)

        #expect(cachedResponseData(context, key: "popular") == Data([2]))
        #expect(try context.fetchCount(FetchDescriptor<CachedResponse>()) == 1)
    }

    @Test func freshAnswerIsReturnedAndCached() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        let data = try await fetchWithCacheFallback(context, key: "popular") {
            Data([1, 2, 3])
        }

        #expect(data == Data([1, 2, 3]))
        #expect(cachedResponseData(context, key: "popular") == Data([1, 2, 3]))
    }

    @Test func cachedAnswerIsReturnedWhenOffline() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        storeCachedResponse(context, key: "popular", data: Data([4, 5]), now: .now)

        let data = try await fetchWithCacheFallback(context, key: "popular") {
            throw NoConnection()
        }

        #expect(data == Data([4, 5]))
    }

    @Test func errorIsRethrownWhenNothingCached() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext

        await #expect(throws: NoConnection.self) {
            try await fetchWithCacheFallback(context, key: "popular") {
                throw NoConnection()
            }
        }
    }
}
