import SwiftData
import SwiftUI

@main
struct MyNextMovieApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: storedModelTypes)
    }
}

private struct RootView: View {
    var body: some View {
        TabView {
            Tab("Movies", systemImage: symbolNameMovies) {
                movieListScreen
            }
            Tab("Saved", systemImage: symbolNameBookmark) {
                savedScreen
            }
            Tab("Search", systemImage: symbolNameSearch, role: .search) {
                searchScreen
            }
        }
    }

    private var savedScreen: some View {
        SavedMoviesView(loadDetails: fetchMovieDetails)
    }

    private var movieListScreen: some View {
        MovieListView(
            viewModel: MovieListViewModel(loadMovies: fetchPopularMovies),
            loadDetails: fetchMovieDetails
        )
    }

    private var searchScreen: some View {
        SearchView(
            viewModel: SearchViewModel(searchMovies: searchTMDBMovies),
            loadDetails: fetchMovieDetails
        )
    }
}
