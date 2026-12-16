import Testing

@testable import MyNextMovie

@MainActor
private final class TestAccount {
    var signedInEmail = ""
    var isOffline = false
    var needsEmailConfirmation = false
    var lastEmail: String?
    var events: [String] = []

    func signIn(_ email: String, _ password: String) throws -> String {
        lastEmail = email
        if isOffline {
            throw NoConnection()
        }
        signedInEmail = email
        return email
    }

    func signUp(_ email: String, _ password: String) throws -> String {
        lastEmail = email
        if isOffline {
            throw NoConnection()
        }
        if needsEmailConfirmation {
            return ""
        }
        signedInEmail = email
        return email
    }

    func signOut() throws {
        events.append("signOut")
        signedInEmail = ""
    }

    func sync() throws {
        events.append("sync")
        if isOffline {
            throw NoConnection()
        }
    }

    func clear() {
        events.append("clear")
    }
}

@MainActor
private func makeViewModel(_ account: TestAccount) -> AccountViewModel {
    return AccountViewModel(
        account: AccountService(
            signedInEmail: { account.signedInEmail },
            signIn: { email, password in try account.signIn(email, password) },
            signUp: { email, password in try account.signUp(email, password) },
            signOut: { try account.signOut() }
        ),
        syncSavedMovies: { try account.sync() },
        clearSavedMovies: { account.clear() }
    )
}

@MainActor
struct AccountViewModelTests {
    @Test func startsSignedOut() {
        let viewModel = makeViewModel(TestAccount())

        #expect(!viewModel.isSignedIn)
    }

    @Test func newAccountNeedsLongEnoughPassword() {
        let viewModel = makeViewModel(TestAccount())
        viewModel.email = "someone@example.com"
        viewModel.password = "123"

        #expect(viewModel.canSignIn)
        #expect(!viewModel.canSignUp)
    }

    @Test func signInTrimsEmailClearsPasswordAndSyncs() async {
        let account = TestAccount()
        let viewModel = makeViewModel(account)
        viewModel.email = "  someone@example.com  "
        viewModel.password = "secret"

        await viewModel.signIn()

        #expect(account.lastEmail == "someone@example.com")
        #expect(viewModel.password.isEmpty)
        #expect(account.events == ["sync"])
    }

    @Test func showsErrorWhenSignInFails() async {
        let account = TestAccount()
        account.isOffline = true
        let viewModel = makeViewModel(account)
        viewModel.email = "someone@example.com"
        viewModel.password = "secret"

        await viewModel.signIn()

        #expect(viewModel.state == .failed)
        #expect(viewModel.errorMessage == "No connection")
        #expect(!viewModel.isSignedIn)
    }

    @Test func signUpSignsInWhenNoConfirmationIsNeeded() async {
        let viewModel = makeViewModel(TestAccount())
        viewModel.email = "someone@example.com"
        viewModel.password = "secret1"

        await viewModel.signUp()

        #expect(viewModel.isSignedIn)
    }

    @Test func signUpWaitsForEmailConfirmation() async {
        let account = TestAccount()
        account.needsEmailConfirmation = true
        let viewModel = makeViewModel(account)
        viewModel.email = "someone@example.com"
        viewModel.password = "secret1"

        await viewModel.signUp()

        #expect(viewModel.isWaitingForEmailConfirmation)
        #expect(!viewModel.isSignedIn)
    }

    @Test func userFromLastTimeIsSignedInAtOnce() {
        let account = TestAccount()
        account.signedInEmail = "someone@example.com"

        let viewModel = makeViewModel(account)

        #expect(viewModel.isSignedIn)
    }

    @Test func doesNotSyncWhenSignedOut() async {
        let account = TestAccount()
        let viewModel = makeViewModel(account)

        await viewModel.syncSavedMovies()

        #expect(account.events.isEmpty)
    }

    @Test func showsErrorWhenSyncFails() async {
        let account = TestAccount()
        account.signedInEmail = "someone@example.com"
        account.isOffline = true
        let viewModel = makeViewModel(account)

        await viewModel.syncSavedMovies()

        #expect(viewModel.syncState == .failed)
        #expect(viewModel.syncErrorMessage == "No connection")
    }

    @Test func syncWorksAgainAfterFailure() async {
        let account = TestAccount()
        account.signedInEmail = "someone@example.com"
        account.isOffline = true
        let viewModel = makeViewModel(account)
        await viewModel.syncSavedMovies()

        account.isOffline = false
        await viewModel.syncSavedMovies()

        #expect(viewModel.syncState == .loaded)
    }

    @Test func signOutSyncsThenClearsDevice() async {
        let account = TestAccount()
        account.signedInEmail = "someone@example.com"
        let viewModel = makeViewModel(account)

        await viewModel.signOut()

        #expect(account.events == ["sync", "signOut", "clear"])
        #expect(!viewModel.isSignedIn)
    }
}
