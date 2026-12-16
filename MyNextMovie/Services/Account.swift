/// Logs in or creates an account. Returns the signed-in email, or "" when the account waits for email confirmation.
typealias AccountRequest = (_ email: String, _ password: String) async throws -> String

/// Any functions that sign the user in and out.
/// View models take one as a parameter, so tests and previews
/// can pass fake accounts while the app passes Supabase.
struct AccountService {
    let signedInEmail: @MainActor () -> String
    let signIn: AccountRequest
    let signUp: AccountRequest
    let signOut: () async throws -> Void
}

/// Functions that read and change the saved movies table of the signed-in account.
struct SavedMoviesCloud {
    let fetchMovies: () async throws -> [CloudSavedMovie]
    let uploadMovies: (_ cloudMovies: [CloudSavedMovie]) async throws -> Void
    let removeMovie: (_ movieId: Int) async throws -> Void
}
