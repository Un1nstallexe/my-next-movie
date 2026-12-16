import SwiftUI

struct AccountView: View {
    let viewModel: AccountViewModel

    var body: some View {
        NavigationStack {
            Form {
                signedInSection
                savedMoviesSection
                signOutSection
            }
            .navigationTitle("Account")
        }
    }

    private var signedInSection: some View {
        Section("Signed in as") {
            Text(viewModel.signedInEmail)
        }
    }

    private var savedMoviesSection: some View {
        Section("Saved movies") {
            syncStatus
        }
    }

    private var signOutSection: some View {
        Section {
            Button("Sign Out", role: .destructive) { Task { await viewModel.signOut() } }
        } footer: {
            Text("Your saved movies stay on your account and disappear from this device.")
        }
    }

    @ViewBuilder
    private var syncStatus: some View {
        switch viewModel.syncState {
        case .idle, .loading:
            syncingStatus
        case .loaded:
            Label("In sync with your account", systemImage: symbolNameSynced)
        case .failed:
            failedSyncStatus
        }
    }

    private var syncingStatus: some View {
        HStack {
            ProgressView()
            Text("Syncing with your account")
        }
    }

    private var failedSyncStatus: some View {
        VStack(alignment: .leading, spacing: spacingSmall) {
            Text(viewModel.syncErrorMessage)
                .foregroundStyle(.red)
            Button("Try again") { Task { await viewModel.syncSavedMovies() } }
        }
    }
}

#Preview {
    AccountView(viewModel: previewAccountViewModel(signedInEmail: testAccountEmail))
}
