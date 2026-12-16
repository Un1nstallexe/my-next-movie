import SwiftUI

struct SignInView: View {
    @Bindable var viewModel: AccountViewModel

    var body: some View {
        VStack(spacing: spacingLarge) {
            Spacer()
            Image(systemName: symbolNameMovies)
                .font(.system(size: 64))
                .foregroundStyle(.tint)
            Text("My Next Movie")
                .font(.largeTitle.bold())
            Text("Sign in to keep your saved movies on every device.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            credentialFields
            actionButtons
            statusMessage
            Spacer()
        }
        .padding(spacingExtraLarge)
    }

    private var credentialFields: some View {
        VStack(spacing: spacingMedium) {
            TextField("Email", text: $viewModel.email)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.emailAddress)
                .textFieldStyle(.roundedBorder)
            SecureField("Password", text: $viewModel.password)
                .textContentType(.password)
                .textFieldStyle(.roundedBorder)
                .onSubmit { Task { await viewModel.signIn() } }
        }
    }

    private var actionButtons: some View {
        HStack(spacing: spacingMedium) {
            Button("Sign In") { Task { await viewModel.signIn() } }
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.canSignIn)
            Button("Create Account") { Task { await viewModel.signUp() } }
                .buttonStyle(.bordered)
                .disabled(!viewModel.canSignUp)
        }
    }

    @ViewBuilder
    private var statusMessage: some View {
        if viewModel.state == .loading {
            ProgressView()
        } else if viewModel.state == .failed {
            Text(viewModel.errorMessage)
                .foregroundStyle(.red)
                .multilineTextAlignment(.center)
        } else if viewModel.isWaitingForEmailConfirmation {
            Text("Click the link in the email we sent you, then sign in.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        } else {
            Text(
                "The password must have at least \(minimumPasswordLength) characters to create an account."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    SignInView(viewModel: previewAccountViewModel(signedInEmail: ""))
}
