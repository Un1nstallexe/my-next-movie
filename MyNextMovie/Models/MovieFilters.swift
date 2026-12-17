import Foundation

nonisolated struct MovieFilters: Codable, Equatable {
    let genreIds: [Int]
    let fromYear: Int
    let toYear: Int
    let people: [String]
    let keywords: [String]
    let title: String
}

let noYear = 0
let earliestMovieYear = 1880
let yearsAheadOfToday = 5
let maxFilterValues = 3

let noMovieFilters = MovieFilters(
    genreIds: [], fromYear: noYear, toYear: noYear, people: [], keywords: [], title: "")

func yearOfToday() -> Int {
    return Calendar.current.component(.year, from: Date())
}

func validatedFilters(_ filters: MovieFilters, currentYear: Int) -> MovieFilters {
    let lastYear = currentYear + yearsAheadOfToday
    var fromYear = validYear(filters.fromYear, lastYear: lastYear)
    var toYear = validYear(filters.toYear, lastYear: lastYear)
    if fromYear != noYear && toYear != noYear && fromYear > toYear {
        swap(&fromYear, &toYear)
    }
    let knownGenreIds = filters.genreIds.filter { positionInGenreTable($0) != genreNotInTable }
    return MovieFilters(
        genreIds: uniqueValues(knownGenreIds),
        fromYear: fromYear,
        toYear: toYear,
        people: cleanedNames(filters.people),
        keywords: cleanedNames(filters.keywords),
        title: filters.title.trimmingCharacters(in: .whitespacesAndNewlines))
}

func hasAnyFilter(_ filters: MovieFilters) -> Bool {
    return !filters.genreIds.isEmpty
        || filters.fromYear != noYear
        || filters.toYear != noYear
        || !filters.people.isEmpty
        || !filters.keywords.isEmpty
        || !filters.title.isEmpty
}

func moviesMatchingFilters(_ movies: [Movie], _ filters: MovieFilters) -> [Movie] {
    var matchingMovies: [Movie] = []
    for movie in movies {
        if movieHasAnyGenre(movie, filters.genreIds)
            && movieReleasedInYears(movie, fromYear: filters.fromYear, toYear: filters.toYear)
        {
            matchingMovies.append(movie)
        }
    }
    return matchingMovies
}

func filtersSummary(_ filters: MovieFilters) -> String {
    var parts: [String] = []
    if !filters.genreIds.isEmpty {
        parts.append(filters.genreIds.map(genreName).joined(separator: ", "))
    }
    if filters.fromYear != noYear || filters.toYear != noYear {
        parts.append(yearRangeText(fromYear: filters.fromYear, toYear: filters.toYear))
    }
    if !filters.people.isEmpty {
        parts.append(filters.people.joined(separator: ", "))
    }
    if !filters.keywords.isEmpty {
        parts.append(filters.keywords.joined(separator: ", "))
    }
    if !filters.title.isEmpty {
        parts.append(filters.title)
    }
    return parts.joined(separator: textSeparator)
}

func yearRangeText(fromYear: Int, toYear: Int) -> String {
    if fromYear != noYear && toYear != noYear {
        return "\(fromYear)\u{2013}\(toYear)"
    }
    if fromYear != noYear {
        return "\(fromYear) or later"
    }
    if toYear != noYear {
        return "up to \(toYear)"
    }
    return ""
}

private func validYear(_ year: Int, lastYear: Int) -> Int {
    if year < earliestMovieYear || year > lastYear {
        return noYear
    }
    return year
}

private func cleanedNames(_ names: [String]) -> [String] {
    let trimmedNames = names.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    return uniqueValues(trimmedNames.filter { !$0.isEmpty })
}

private func uniqueValues<Value: Equatable>(_ values: [Value]) -> [Value] {
    var uniqueList: [Value] = []
    for value in values where !uniqueList.contains(value) {
        uniqueList.append(value)
    }
    return Array(uniqueList.prefix(maxFilterValues))
}

private func movieHasAnyGenre(_ movie: Movie, _ genreIds: [Int]) -> Bool {
    if genreIds.isEmpty {
        return true
    }
    return movie.genreIds.contains { genreIds.contains($0) }
}

private func movieReleasedInYears(_ movie: Movie, fromYear: Int, toYear: Int) -> Bool {
    if fromYear == noYear && toYear == noYear {
        return true
    }
    guard let year = Int(releaseYear(movie)) else {
        return false
    }
    let startsInTime = fromYear == noYear || year >= fromYear
    let endsInTime = toYear == noYear || year <= toYear
    return startsInTime && endsInTime
}
