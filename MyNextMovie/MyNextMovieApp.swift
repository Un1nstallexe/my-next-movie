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
    @Environment(\.modelContext) private var modelContext
    @State private var account: AccountViewModel?

    var body: some View {
        Group {
            if let account {
                screen(for: account)
            }
        }
        .onAppear {
            if account == nil {
                account = makeAccountViewModel()
            }
        }
    }

    @ViewBuilder
    private func screen(for account: AccountViewModel) -> some View {
        if account.isSignedIn {
            AppTabs(
                viewModel: account,
                loadPopularMovies: loadPopularMoviesWithCache,
                loadDetails: loadDetailsWithCache
            )
        } else {
            SignInView(viewModel: account)
        }
    }

    private func makeAccountViewModel() -> AccountViewModel {
        let context = modelContext
        let viewModel = AccountViewModel(
            account: supabaseAccountService,
            syncSavedMovies: {
                try await syncSavedMovies(context, cloud: supabaseSavedMoviesCloud)
            },
            clearSavedMovies: { clearSavedMovies(context) }
        )
        #if DEBUG
            viewModel.email = testAccountEmail
            viewModel.password = testAccountPassword
        #endif
        return viewModel
    }

    private func loadPopularMoviesWithCache() async throws -> [Movie] {
        return try await loadPopularMovies(cache: modelContext)
    }

    private func loadDetailsWithCache(movieId: Int) async throws -> MovieDetails {
        return try await loadTMDBMovieDetails(movieId: movieId, cache: modelContext)
    }
}

private struct AppTabs: View {
    let viewModel: AccountViewModel
    let loadPopularMovies: MovieLoader
    let loadDetails: MovieDetailsLoader

    @Environment(\.scenePhase) private var scenePhase
    @Query(filter: #Predicate<SavedMovie> { !$0.isInCloud }) private var unsyncedSavedMovies:
        [SavedMovie]
    @Query private var removedSavedMovies: [RemovedSavedMovie]

    private var unsyncedChangeCount: Int {
        return unsyncedSavedMovies.count + removedSavedMovies.count
    }

    var body: some View {
        TabView {
            Tab("Movies", systemImage: symbolNameMovies) {
                movieListScreen
            }
            Tab("Saved", systemImage: symbolNameBookmark) {
                savedScreen
            }
            Tab("Cinemas", systemImage: symbolNameCinema) {
                cinemaMap
            }
            Tab("Account", systemImage: symbolNameAccount) {
                AccountView(viewModel: viewModel)
            }
            Tab("Search", systemImage: symbolNameSearch, role: .search) {
                searchScreen
            }
        }
        .task {
            await viewModel.syncSavedMovies()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await viewModel.syncSavedMovies() }
            }
        }
        .onChange(of: unsyncedChangeCount) { oldCount, newCount in
            if newCount > oldCount {
                Task { await viewModel.syncSavedMovies() }
            }
        }
    }

    private var savedScreen: some View {
        SavedMoviesView(loadDetails: loadDetails)
    }

    private var cinemaMap: some View {
        let viewModel = CinemaMapViewModel(
            cinemas: wroclawCinemas,
            findUserLocation: findUserLocation,
            lastKnownLocation: lastKnownUserLocation)
        return CinemaMapView(
            viewModel: viewModel,
            findRoute: findMapKitRoute,
            placement: .tab)
    }

    private var movieListScreen: some View {
        MovieListView(
            viewModel: MovieListViewModel(loadMovies: loadPopularMovies),
            loadDetails: loadDetails
        )
    }

    private var searchScreen: some View {
        let wishViewModel = WishSearchViewModel(
            parseWish: parseWishWithAI,
            searchByFilters: searchTMDBMoviesByFilters,
            searchByText: searchTMDBMovies)
        return SearchView(
            viewModel: SearchViewModel(searchMovies: searchTMDBMovies),
            wishViewModel: wishViewModel, loadDetails: loadDetails)
    }
}
