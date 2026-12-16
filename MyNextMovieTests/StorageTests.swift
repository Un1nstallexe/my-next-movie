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
