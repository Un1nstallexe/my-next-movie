import Foundation
import SwiftData

func fetchSavedMovies(_ context: ModelContext, movieId: Int) -> [SavedMovie] {
    let descriptor = FetchDescriptor<SavedMovie>(
        predicate: #Predicate { savedMovie in savedMovie.movieId == movieId }
    )
    return (try? context.fetch(descriptor)) ?? []
}

func isMovieSaved(_ context: ModelContext, movieId: Int) -> Bool {
    return !fetchSavedMovies(context, movieId: movieId).isEmpty
}

func toggleSavedMovie(_ context: ModelContext, _ movie: Movie, now: Date) {
    let savedCopies = fetchSavedMovies(context, movieId: movie.id)
    if savedCopies.isEmpty {
        context.insert(SavedMovie(movie: movie, savedAt: now, isInCloud: false))
        return
    }
    for savedCopy in savedCopies {
        if savedCopy.isInCloud {
            markRemovedMovie(context, movieId: savedCopy.movieId)
        }
        context.delete(savedCopy)
    }
}

func fetchRemovedMovies(_ context: ModelContext, movieId: Int) -> [RemovedSavedMovie] {
    let descriptor = FetchDescriptor<RemovedSavedMovie>(
        predicate: #Predicate { removedMovie in removedMovie.movieId == movieId }
    )
    return (try? context.fetch(descriptor)) ?? []
}

func markRemovedMovie(_ context: ModelContext, movieId: Int) {
    if fetchRemovedMovies(context, movieId: movieId).isEmpty {
        context.insert(RemovedSavedMovie(movieId: movieId))
    }
}

func clearSavedMovies(_ context: ModelContext) {
    let savedMovies = (try? context.fetch(FetchDescriptor<SavedMovie>())) ?? []
    for savedMovie in savedMovies {
        context.delete(savedMovie)
    }
    let removedMovies = (try? context.fetch(FetchDescriptor<RemovedSavedMovie>())) ?? []
    for removedMovie in removedMovies {
        context.delete(removedMovie)
    }
}

func movieFromSaved(_ savedMovie: SavedMovie) -> Movie {
    return Movie(
        id: savedMovie.movieId,
        title: savedMovie.title,
        overview: savedMovie.overview,
        releaseDate: savedMovie.releaseDate,
        posterPath: savedMovie.posterPath,
        voteAverage: savedMovie.voteAverage,
        genreIds: savedMovie.genreIds
    )
}

func moviesFromSaved(_ savedMovies: [SavedMovie]) -> [Movie] {
    return savedMovies.map(movieFromSaved)
}

let maxSearchHistoryCount = 10

func recordSearch(_ context: ModelContext, query: String, now: Date) {
    let trimmedQuery = query.trimmingCharacters(in: .whitespaces)
    if trimmedQuery.isEmpty {
        return
    }
    let descriptor = FetchDescriptor<SearchHistoryEntry>(
        predicate: #Predicate { entry in entry.query == trimmedQuery }
    )
    let existingEntries = (try? context.fetch(descriptor)) ?? []
    if let entry = existingEntries.first {
        entry.searchedAt = now
    } else {
        context.insert(SearchHistoryEntry(query: trimmedQuery, searchedAt: now))
    }
    removeOldSearches(context)
}

func recentSearches(_ context: ModelContext) -> [SearchHistoryEntry] {
    var descriptor = FetchDescriptor<SearchHistoryEntry>(
        sortBy: [SortDescriptor(\.searchedAt, order: .reverse)]
    )
    descriptor.fetchLimit = maxSearchHistoryCount
    return (try? context.fetch(descriptor)) ?? []
}

func clearSearchHistory(_ context: ModelContext) {
    let entries = (try? context.fetch(FetchDescriptor<SearchHistoryEntry>())) ?? []
    for entry in entries {
        context.delete(entry)
    }
}

private func removeOldSearches(_ context: ModelContext) {
    let descriptor = FetchDescriptor<SearchHistoryEntry>(
        sortBy: [SortDescriptor(\.searchedAt, order: .reverse)]
    )
    let entries = (try? context.fetch(descriptor)) ?? []
    for entry in entries.dropFirst(maxSearchHistoryCount) {
        context.delete(entry)
    }
}

func storeCachedResponse(_ context: ModelContext, key: String, data: Data, now: Date) {
    let descriptor = FetchDescriptor<CachedResponse>(
        predicate: #Predicate { response in response.key == key }
    )
    let existingResponses = (try? context.fetch(descriptor)) ?? []
    if let response = existingResponses.first {
        response.data = data
        response.fetchedAt = now
    } else {
        context.insert(CachedResponse(key: key, data: data, fetchedAt: now))
    }
}

func cachedResponseData(_ context: ModelContext, key: String) -> Data {
    let descriptor = FetchDescriptor<CachedResponse>(
        predicate: #Predicate { response in response.key == key }
    )
    let responses = (try? context.fetch(descriptor)) ?? []
    return responses.first?.data ?? Data()
}

func fetchWithCacheFallback(
    _ context: ModelContext,
    key: String,
    fetch: () async throws -> Data
) async throws -> Data {
    do {
        let data = try await fetch()
        storeCachedResponse(context, key: key, data: data, now: .now)
        return data
    } catch {
        let cachedData = cachedResponseData(context, key: key)
        if cachedData.isEmpty {
            throw error
        }
        return cachedData
    }
}
