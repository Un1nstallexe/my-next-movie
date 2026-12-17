import Foundation
import Observation

private let maxWishLength = 200
private let noFiltersReason = "No filters found in the sentence."

@Observable
final class WishSearchViewModel {
    var wish = ""
    private(set) var state = LoadState.idle
    private(set) var movies: [Movie] = []
    private(set) var errorMessage = ""
    private(set) var filters = noMovieFilters
    private(set) var plainSearchReason = ""

    private let parseWish: MovieWishParser
    private let searchByFilters: FilteredMovieSearch
    private let searchByText: MovieSearch
    private let currentYear: Int

    init(
        parseWish: @escaping MovieWishParser,
        searchByFilters: @escaping FilteredMovieSearch,
        searchByText: @escaping MovieSearch,
        currentYear: Int = yearOfToday()
    ) {
        self.parseWish = parseWish
        self.searchByFilters = searchByFilters
        self.searchByText = searchByText
        self.currentYear = currentYear
    }

    var isPlainSearch: Bool {
        return !plainSearchReason.isEmpty
    }

    var canSearch: Bool {
        return !wish.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && state != .loading
    }

    func search() async {
        let trimmedWish = wish.trimmingCharacters(in: .whitespacesAndNewlines)
        let sentence = String(
            String.UnicodeScalarView(trimmedWish.unicodeScalars.prefix(maxWishLength)))
        if sentence.isEmpty {
            return
        }
        state = .loading
        plainSearchReason = ""
        filters = await askModel(about: sentence)
        do {
            if hasAnyFilter(filters) {
                movies = try await searchByFilters(filters)
            } else {
                movies = try await searchByText(sentence, noGenreId)
            }
            state = .loaded
        } catch {
            errorMessage = error.localizedDescription
            state = .failed
        }
    }

    private func askModel(about sentence: String) async -> MovieFilters {
        do {
            let answer = try await parseWish(sentence)
            let checkedFilters = validatedFilters(answer, currentYear: currentYear)
            if hasAnyFilter(checkedFilters) {
                return checkedFilters
            }
            plainSearchReason = noFiltersReason
        } catch {
            plainSearchReason = error.localizedDescription
        }
        return noMovieFilters
    }
}
