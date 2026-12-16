import SwiftUI

struct PopularMoviesPreview<Content: View>: View {
    @State private var viewModel = MovieListViewModel(loadMovies: fetchPopularMovies)
    private let content: ([Movie]) -> Content

    init(@ViewBuilder content: @escaping ([Movie]) -> Content) {
        self.content = content
    }

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .loading:
                ProgressView()
            case .loaded:
                content(viewModel.movies)
            case .failed:
                Text(viewModel.errorMessage)
            }
        }
        .task { await viewModel.loadIfNeeded() }
    }
}
