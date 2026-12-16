import Foundation
import SwiftData
import Testing

@testable import MyNextMovie

@MainActor
private final class TestCloud {
    var movies: [CloudSavedMovie] = []
    var isOffline = false
    var uploadedBatches: [[CloudSavedMovie]] = []

    var savedMovies: SavedMoviesCloud {
        return SavedMoviesCloud(
            fetchMovies: { try self.fetch() },
            uploadMovies: { try self.upload($0) },
            removeMovie: { try self.remove($0) }
        )
    }

    private func checkOnline() throws {
        if isOffline {
            throw NoConnection()
        }
    }

    private func fetch() throws -> [CloudSavedMovie] {
        try checkOnline()
        return movies
    }

    private func upload(_ cloudMovies: [CloudSavedMovie]) throws {
        try checkOnline()
        uploadedBatches.append(cloudMovies)
        for cloudMovie in cloudMovies where !movies.contains(where: { $0.id == cloudMovie.id }) {
            movies.append(cloudMovie)
        }
    }

    private func remove(_ movieId: Int) throws {
        try checkOnline()
        movies.removeAll { $0.id == movieId }
    }
}

private let syncDate = Date(timeIntervalSince1970: 0)
private let laterDate = Date(timeIntervalSince1970: 3600)

@MainActor
struct SavedMoviesSyncTests {
    @Test func movieSavedOnDeviceGoesToAccount() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        let movie = testMovies[0]

        toggleSavedMovie(context, movie, now: syncDate)
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        #expect(cloud.movies.map(\.id) == [movie.id])
        #expect(fetchSavedMovies(context, movieId: movie.id).first?.isInCloud == true)
    }

    @Test func movieIsSentOnlyOnce() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()

        toggleSavedMovie(context, testMovies[0], now: syncDate)
        try await syncSavedMovies(context, cloud: cloud.savedMovies)
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        #expect(cloud.uploadedBatches.count == 1)
    }

    @Test func movieFromAccountComesToDevice() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        let movie = testMovies[1]
        cloud.movies = [
            cloudMovieFromSaved(SavedMovie(movie: movie, savedAt: syncDate, isInCloud: true))
        ]

        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        let savedMovies = fetchSavedMovies(context, movieId: movie.id)
        #expect(moviesFromSaved(savedMovies) == [movie])
        #expect(savedMovies.first?.isInCloud == true)
    }

    @Test func deviceAndAccountListsAreMerged() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        cloud.movies = [
            cloudMovieFromSaved(
                SavedMovie(movie: testMovies[0], savedAt: syncDate, isInCloud: true))
        ]
        toggleSavedMovie(context, testMovies[1], now: syncDate)

        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        let deviceIds = try context.fetch(FetchDescriptor<SavedMovie>()).map(\.movieId)
        #expect(Set(deviceIds) == Set([testMovies[0].id, testMovies[1].id]))
        #expect(Set(cloud.movies.map(\.id)) == Set([testMovies[0].id, testMovies[1].id]))
    }

    @Test func movieRemovedOnDeviceIsRemovedFromAccount() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        let movie = testMovies[0]
        toggleSavedMovie(context, movie, now: syncDate)
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        toggleSavedMovie(context, movie, now: syncDate)
        #expect(try context.fetchCount(FetchDescriptor<RemovedSavedMovie>()) == 1)

        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        #expect(cloud.movies.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<RemovedSavedMovie>()) == 0)
    }

    @Test func movieRemovedOnAnotherDeviceIsRemovedHere() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        let movie = testMovies[0]
        cloud.movies = [
            cloudMovieFromSaved(SavedMovie(movie: movie, savedAt: syncDate, isInCloud: true))
        ]
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        cloud.movies = []
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        #expect(fetchSavedMovies(context, movieId: movie.id).isEmpty)
    }

    @Test func changesMadeOfflineAreSentWithTheNextSync() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        let removedMovie = testMovies[0]
        let savedMovie = testMovies[1]
        cloud.movies = [
            cloudMovieFromSaved(SavedMovie(movie: removedMovie, savedAt: syncDate, isInCloud: true))
        ]
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        cloud.isOffline = true
        toggleSavedMovie(context, removedMovie, now: syncDate)
        toggleSavedMovie(context, savedMovie, now: syncDate)
        await #expect(throws: NoConnection.self) {
            try await syncSavedMovies(context, cloud: cloud.savedMovies)
        }
        #expect(cloud.movies.map(\.id) == [removedMovie.id])

        cloud.isOffline = false
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        #expect(cloud.movies.map(\.id) == [savedMovie.id])
    }

    @Test func movieRemovedAndSavedAgainOfflineStays() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext
        let cloud = TestCloud()
        let movie = testMovies[0]
        cloud.movies = [
            cloudMovieFromSaved(SavedMovie(movie: movie, savedAt: syncDate, isInCloud: true))
        ]
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        toggleSavedMovie(context, movie, now: syncDate)
        toggleSavedMovie(context, movie, now: laterDate)
        try await syncSavedMovies(context, cloud: cloud.savedMovies)

        #expect(cloud.movies.map(\.savedAt) == [laterDate])
        #expect(try context.fetchCount(FetchDescriptor<RemovedSavedMovie>()) == 0)
    }
}

@MainActor
struct CloudSavedMovieTests {
    @Test func encodesColumnNamesInSnakeCase() throws {
        let cloudMovie = cloudMovieFromSaved(
            SavedMovie(movie: testMovies[0], savedAt: syncDate, isInCloud: false))

        let data = try JSONEncoder().encode(cloudMovie)
        let keys = Set((try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]).keys)

        #expect(
            keys.isSuperset(of: [
                "release_date", "poster_path", "vote_average", "genre_ids", "saved_at",
            ]))
    }

    @Test func cloudCopyKeepsEveryMovieField() {
        let movie = testMovies[0]
        let savedMovie = SavedMovie(movie: movie, savedAt: syncDate, isInCloud: false)

        #expect(movieFromCloud(cloudMovieFromSaved(savedMovie)) == movie)
    }
}
