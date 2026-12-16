import Foundation
import Observation

/// A class only because SwiftUI's @Observable requires one.
@Observable
final class AccountViewModel {
    var email = ""
    var password = ""

    private(set) var signedInEmail: String
    private(set) var state = LoadState.idle
    private(set) var errorMessage = ""
    private(set) var isWaitingForEmailConfirmation = false
    private(set) var syncState = LoadState.idle
    private(set) var syncErrorMessage = ""

    private let account: AccountService
    private let syncMovies: () async throws -> Void
    private let clearSavedMovies: @MainActor () -> Void
    private var activeSync: Task<Void, Never>?
    private var isSyncRequested = false

    init(
        account: AccountService,
        syncSavedMovies: @escaping () async throws -> Void,
        clearSavedMovies: @escaping @MainActor () -> Void
    ) {
        self.account = account
        self.syncMovies = syncSavedMovies
        self.clearSavedMovies = clearSavedMovies
        self.signedInEmail = account.signedInEmail()
    }

    var isSignedIn: Bool {
        return !signedInEmail.isEmpty
    }

    var canSignIn: Bool {
        return !trimmedEmail.isEmpty && !password.isEmpty && state != .loading
    }

    var canSignUp: Bool {
        return canSignIn && password.count >= minimumPasswordLength
    }

    private var trimmedEmail: String {
        return email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func signIn() async {
        guard canSignIn else {
            return
        }
        await submit(account.signIn)
    }

    func signUp() async {
        guard canSignUp else {
            return
        }
        await submit(account.signUp)
    }

    func syncSavedMovies() async {
        guard isSignedIn else {
            return
        }
        if let activeSync {
            isSyncRequested = true
            await activeSync.value
            return
        }
        let sync = Task { await runSyncRequests() }
        activeSync = sync
        await sync.value
    }

    func signOut() async {
        await syncSavedMovies()
        try? await account.signOut()
        signedInEmail = ""
        syncState = .idle
        syncErrorMessage = ""
        clearSavedMovies()
    }

    private func submit(_ request: AccountRequest) async {
        state = .loading
        errorMessage = ""
        isWaitingForEmailConfirmation = false
        do {
            let signedInAs = try await request(trimmedEmail, password)
            if signedInAs.isEmpty {
                isWaitingForEmailConfirmation = true
                state = .loaded
                return
            }
            signedInEmail = signedInAs
            password = ""
            state = .loaded
            await syncSavedMovies()
        } catch {
            errorMessage = error.localizedDescription
            state = .failed
        }
    }

    private func runSyncRequests() async {
        repeat {
            isSyncRequested = false
            await runSync()
        } while isSyncRequested
        activeSync = nil
    }

    private func runSync() async {
        guard isSignedIn else {
            return
        }
        syncState = .loading
        syncErrorMessage = ""
        do {
            try await syncMovies()
            syncState = .loaded
        } catch {
            syncErrorMessage = error.localizedDescription
            syncState = .failed
        }
    }
}

func previewAccountViewModel(signedInEmail: String) -> AccountViewModel {
    let account = AccountService(
        signedInEmail: { signedInEmail },
        signIn: { email, _ in email },
        signUp: { email, _ in email },
        signOut: {}
    )
    return AccountViewModel(
        account: account,
        syncSavedMovies: {},
        clearSavedMovies: {}
    )
}
