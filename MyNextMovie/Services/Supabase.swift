import Foundation
import Supabase

let minimumPasswordLength = 6
let testAccountEmail = "test@test.test"
let testAccountPassword = "test"

private let savedMoviesTable = "saved_movies"
private let idColumn = "id"
private let savedAtColumn = "saved_at"
private let savedMoviesConflictColumns = "user_id,id"
private let missingSupabaseKeysMessage =
    "Missing Supabase keys. Add them to Config/Secrets.xcconfig."

nonisolated struct SupabaseError: LocalizedError {
    let message: String

    var errorDescription: String? {
        return message
    }
}

nonisolated struct CloudSavedMovie: Codable, Equatable {
    let id: Int
    let title: String
    let overview: String
    let releaseDate: String
    let posterPath: String?
    let voteAverage: Double
    let genreIds: [Int]
    let savedAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case overview
        case releaseDate = "release_date"
        case posterPath = "poster_path"
        case voteAverage = "vote_average"
        case genreIds = "genre_ids"
        case savedAt = "saved_at"
    }
}

let supabaseFunctionMovieFilters = "movie-filters"

nonisolated struct MovieWishRequest: Encodable {
    let wish: String
}

nonisolated struct FunctionErrorBody: Decodable {
    let message: String
}

func parseWishWithAI(_ wish: String) async throws
    -> MovieFilters
{
    let client = try requireSupabaseClient()
    let options = FunctionInvokeOptions(
        body: MovieWishRequest(wish: wish))
    do {
        return try await client.functions.invoke(
            supabaseFunctionMovieFilters, options: options)
    } catch FunctionsError.httpError(let status, let data) {
        throw SupabaseError(
            message: functionErrorMessage(
                statusCode: status, data: data))
    }
}

func functionErrorMessage(statusCode: Int, data: Data) -> String {
    if let body = try? JSONDecoder().decode(FunctionErrorBody.self, from: data) {
        return body.message
    }
    return "The AI search failed with status \(statusCode)."
}

private var supabaseClient: SupabaseClient?

private func requireSupabaseClient() throws -> SupabaseClient {
    if let supabaseClient {
        return supabaseClient
    }
    let anonKey = supabaseAnonKey()
    guard let url = URL(string: supabaseURL()), url.host != nil, !anonKey.isEmpty else {
        throw SupabaseError(message: missingSupabaseKeysMessage)
    }
    let client = SupabaseClient(supabaseURL: url, supabaseKey: anonKey)
    supabaseClient = client
    return client
}

func supabaseSignedInEmail() -> String {
    guard let client = try? requireSupabaseClient() else {
        return ""
    }
    return client.auth.currentUser?.email ?? ""
}

func signInToSupabase(email: String, password: String) async throws -> String {
    let client = try requireSupabaseClient()
    let session = try await client.auth.signIn(email: email, password: password)
    return session.user.email ?? ""
}

func signUpToSupabase(email: String, password: String) async throws -> String {
    let client = try requireSupabaseClient()
    let response = try await client.auth.signUp(email: email, password: password)
    switch response {
    case .session(let session):
        return session.user.email ?? ""
    case .user:
        return ""
    }
}

func signOutOfSupabase() async throws {
    let client = try requireSupabaseClient()
    try? await client.auth.signOut()
}

let supabaseAccountService = AccountService(
    signedInEmail: supabaseSignedInEmail,
    signIn: signInToSupabase,
    signUp: signUpToSupabase,
    signOut: signOutOfSupabase
)

func fetchCloudSavedMovies() async throws -> [CloudSavedMovie] {
    let client = try requireSupabaseClient()
    let cloudMovies: [CloudSavedMovie] =
        try await client
        .from(savedMoviesTable)
        .select()
        .order(savedAtColumn, ascending: false)
        .execute()
        .value
    return cloudMovies
}

func uploadCloudSavedMovies(_ cloudMovies: [CloudSavedMovie]) async throws {
    if cloudMovies.isEmpty {
        return
    }
    let client = try requireSupabaseClient()
    try await client
        .from(savedMoviesTable)
        .upsert(
            cloudMovies,
            onConflict: savedMoviesConflictColumns,
            returning: .minimal,
            ignoreDuplicates: true
        )
        .execute()
}

func removeCloudSavedMovie(movieId: Int) async throws {
    let client = try requireSupabaseClient()
    try await client
        .from(savedMoviesTable)
        .delete(returning: .minimal)
        .eq(idColumn, value: movieId)
        .execute()
}

let supabaseSavedMoviesCloud = SavedMoviesCloud(
    fetchMovies: fetchCloudSavedMovies,
    uploadMovies: uploadCloudSavedMovies,
    removeMovie: { movieId in try await removeCloudSavedMovie(movieId: movieId) }
)
