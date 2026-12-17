import SwiftData
import SwiftUI

/// How long to wait after the last keystroke before searching.
private let searchDelayAfterTyping = Duration.milliseconds(300)

private let searchInputKeySeparator = "|"

struct SearchView: View {
    @State private var viewModel: SearchViewModel
    @State private var wishViewModel: WishSearchViewModel
    @State private var isShowingAIResults = false
    private let loadDetails: MovieDetailsLoader
    @Environment(\.modelContext) private var modelContext

    init(
        viewModel: SearchViewModel,
        wishViewModel: WishSearchViewModel,
        loadDetails: @escaping MovieDetailsLoader
    ) {
        _viewModel = State(initialValue: viewModel)
        _wishViewModel = State(initialValue: wishViewModel)
        self.loadDetails = loadDetails
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                genreFilter
                askAIControl
                content.frame(maxHeight: .infinity)
            }
            .navigationTitle("Search")
            .searchable(text: $viewModel.query, prompt: "Title or keyword")
            .onSubmit(of: .search, askAI)
            .onChange(of: viewModel.query) {
                isShowingAIResults = false
            }
            .onChange(of: viewModel.selectedGenreId) {
                isShowingAIResults = false
            }
            .navigationDestination(for: Movie.self) { movie in
                MovieDetailView(movie: movie, loadDetails: loadDetails)
            }
            .task(id: searchInputKey(viewModel.query, viewModel.selectedGenreId)) {
                await searchAfterPause()
            }
        }
    }

    private var genreFilter: some View {
        GenreFilter(selectedGenreId: viewModel.selectedGenreId, toggleGenre: viewModel.toggleGenre)
    }

    @ViewBuilder
    private var askAIControl: some View {
        if isShowingAIResults {
            Text(aiFiltersLine)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .padding(.bottom, spacingSmall)
        } else if !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Button(action: askAI) {
                Label("Ask AI", systemImage: symbolNameWish)
            }
            .disabled(wishViewModel.state == .loading)
            .padding(.bottom, spacingSmall)
        }
    }

    private var aiFiltersLine: String {
        if wishViewModel.isPlainSearch {
            return wishViewModel.plainSearchReason
        }
        return filtersSummary(wishViewModel.filters)
    }

    @ViewBuilder
    private var content: some View {
        if isShowingAIResults {
            aiContent
        } else {
            textContent
        }
    }

    @ViewBuilder
    private var textContent: some View {
        switch viewModel.state {
        case .idle:
            SearchStartView(selectQuery: selectQuery)
        case .loading:
            ProgressView()
        case .loaded:
            SearchResults(movies: viewModel.movies, query: viewModel.query)
        case .failed:
            ErrorView(title: "Search failed", message: viewModel.errorMessage) {
                Task { await viewModel.search() }
            }
        }
    }

    @ViewBuilder
    private var aiContent: some View {
        switch wishViewModel.state {
        case .idle, .loading:
            ProgressView()
        case .loaded:
            SearchResults(movies: wishViewModel.movies, query: wishViewModel.wish)
        case .failed:
            ErrorView(title: "Search failed", message: wishViewModel.errorMessage) {
                Task { await wishViewModel.search() }
            }
        }
    }

    /// Waits until the user stops typing. Every keystroke cancels the previous wait.
    private func searchAfterPause() async {
        try? await Task.sleep(for: searchDelayAfterTyping)
        if Task.isCancelled {
            return
        }
        await viewModel.search()
    }

    private func selectQuery(_ query: String) {
        viewModel.query = query
        recordSearch(modelContext, query: query, now: .now)
    }

    private func askAI() {
        recordSearch(modelContext, query: viewModel.query, now: .now)
        wishViewModel.wish = viewModel.query
        isShowingAIResults = true
        Task { await wishViewModel.search() }
    }
}

private struct SearchStartView: View {
    let selectQuery: (String) -> Void
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SearchHistoryEntry.searchedAt, order: .reverse)
    private var searches: [SearchHistoryEntry]

    var body: some View {
        if searches.isEmpty {
            ContentUnavailableView(
                "Find a movie",
                systemImage: symbolNameSearch,
                description: Text("Search by title or keyword, or pick a genre.")
            )
        } else {
            recentSearchList
        }
    }

    private var recentSearchList: some View {
        List {
            Section {
                recentSearchRows
            } header: {
                recentSearchesHeader
            }
        }
        .listStyle(.plain)
    }

    private var recentSearchRows: some View {
        ForEach(searches.prefix(maxSearchHistoryCount)) { entry in
            recentSearchButton(entry.query)
        }
    }

    private var recentSearchesHeader: some View {
        HStack {
            Text("Recent Searches")
            Spacer()
            Button("Clear") {
                clearSearchHistory(modelContext)
            }
        }
    }

    private func recentSearchButton(_ query: String) -> some View {
        Button {
            selectQuery(query)
        } label: {
            Label(query, systemImage: symbolNameHistory)
        }
    }
}

/// Changes whenever the search input changes, which restarts the search task.
private func searchInputKey(_ query: String, _ selectedGenreId: Int) -> String {
    return String(selectedGenreId) + searchInputKeySeparator + query
}

/// Every genre from `genreTable` as a chip in one row that scrolls sideways.
/// Tapping a chip selects its genre, tapping it again clears the selection.
private struct GenreFilter: View {
    let selectedGenreId: Int
    let toggleGenre: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: spacingSmall) {
                ForEach(genreTable) { genre in genreFilterChip(genre.id) }
            }
            .padding(.horizontal)
            .padding(.vertical, spacingSmall)
        }
    }

    private func genreFilterChip(_ genreId: Int) -> some View {
        Button {
            toggleGenre(genreId)
        } label: {
            GenreChip(genreId: genreId, isSelected: genreId == selectedGenreId)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SearchView(
        viewModel: SearchViewModel(searchMovies: searchTMDBMovies),
        wishViewModel: WishSearchViewModel(
            parseWish: parseWishWithAI,
            searchByFilters: searchTMDBMoviesByFilters,
            searchByText: searchTMDBMovies),
        loadDetails: fetchMovieDetails
    )
    .modelContainer(for: storedModelTypes, inMemory: true)
}
