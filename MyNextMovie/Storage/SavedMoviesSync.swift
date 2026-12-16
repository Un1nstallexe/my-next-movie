import Foundation
import SwiftData

func syncSavedMovies(_ context: ModelContext, cloud: SavedMoviesCloud) async throws {
    try await removeMoviesRemovedOnDevice(context, cloud: cloud)
    try await addMoviesFromCloud(context, cloud: cloud)
    try await sendMoviesSavedOnDevice(context, cloud: cloud)
}

func cloudMovieFromSaved(_ savedMovie: SavedMovie) -> CloudSavedMovie {
    return CloudSavedMovie(
        id: savedMovie.movieId,
        title: savedMovie.title,
        overview: savedMovie.overview,
        releaseDate: savedMovie.releaseDate,
        posterPath: savedMovie.posterPath,
        voteAverage: savedMovie.voteAverage,
        genreIds: savedMovie.genreIds,
        savedAt: savedMovie.savedAt
    )
}

func movieFromCloud(_ cloudMovie: CloudSavedMovie) -> Movie {
    return Movie(
        id: cloudMovie.id,
        title: cloudMovie.title,
        overview: cloudMovie.overview,
        releaseDate: cloudMovie.releaseDate,
        posterPath: cloudMovie.posterPath,
        voteAverage: cloudMovie.voteAverage,
        genreIds: cloudMovie.genreIds
    )
}

private func removeMoviesRemovedOnDevice(_ context: ModelContext, cloud: SavedMoviesCloud)
    async throws
{
    let removedMovieIds = fetchAllRemovedMovies(context).map(\.movieId)
    for movieId in removedMovieIds {
        try await cloud.removeMovie(movieId)
        for removedMovie in fetchRemovedMovies(context, movieId: movieId) {
            context.delete(removedMovie)
        }
    }
}

private func addMoviesFromCloud(_ context: ModelContext, cloud: SavedMoviesCloud) async throws {
    let cloudMovies = try await cloud.fetchMovies()
    let cloudMovieIds = Set(cloudMovies.map(\.id))
    for savedMovie in fetchAllSavedMovies(context) where savedMovie.isInCloud {
        if !cloudMovieIds.contains(savedMovie.movieId) {
            context.delete(savedMovie)
        }
    }
    for cloudMovie in cloudMovies {
        if !fetchRemovedMovies(context, movieId: cloudMovie.id).isEmpty {
            continue
        }
        if let localCopy = fetchSavedMovies(context, movieId: cloudMovie.id).first {
            localCopy.isInCloud = true
        } else {
            let movie = movieFromCloud(cloudMovie)
            context.insert(SavedMovie(movie: movie, savedAt: cloudMovie.savedAt, isInCloud: true))
        }
    }
}

private func sendMoviesSavedOnDevice(
    _ context: ModelContext,
    cloud: SavedMoviesCloud
) async throws {
    let cloudMovies = fetchAllSavedMovies(context)
        .filter { !$0.isInCloud }
        .map(cloudMovieFromSaved)
    if cloudMovies.isEmpty {
        return
    }
    try await cloud.uploadMovies(cloudMovies)
    for cloudMovie in cloudMovies {
        let uploadedCopy = fetchSavedMovies(context, movieId: cloudMovie.id)
            .first { $0.savedAt == cloudMovie.savedAt }
        if let uploadedCopy {
            uploadedCopy.isInCloud = true
        } else {
            markRemovedMovie(context, movieId: cloudMovie.id)
        }
    }
}

private func fetchAllSavedMovies(_ context: ModelContext) -> [SavedMovie] {
    return (try? context.fetch(FetchDescriptor<SavedMovie>())) ?? []
}

private func fetchAllRemovedMovies(_ context: ModelContext) -> [RemovedSavedMovie] {
    return (try? context.fetch(FetchDescriptor<RemovedSavedMovie>())) ?? []
}
