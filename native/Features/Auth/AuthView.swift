import SwiftUI

/// Signing in, creating an account and asking for a new password.
struct AuthView: View {
    @Environment(Session.self) private var session

    private enum Mode { case signIn, register }

    @State private var mode: Mode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var repeated = ""
    @State private var isBusy = false
    @State private var message: String?
    @State private var notice: String?
    @FocusState private var focus: Field?

    private enum Field { case email, password, repeated }

    /// True when the app was started by the UI tests.
    private static let isUITest = ProcessInfo.processInfo.arguments.contains("--reset-session")

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: Symbol.box)
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(.onAccent)
                    .frame(width: 84, height: 84)
                    .background(.accent, in: .card)
                    .padding(.top, 48)
                Text("Organizer").brandFont(size: 34, relativeTo: .largeTitle).foregroundStyle(.ink)
                Text(mode == .signIn ? "Melde dich an, um dein Inventar zu öffnen." : "Lege ein Konto an.")
                    .font(.subheadline).foregroundStyle(.inkMuted)

                VStack(spacing: 12) {
                    TextField("E-Mail", text: $email)
                        .textContentType(Self.isUITest ? nil : .username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                        .accessibilityIdentifier("auth-email")
                        .fieldStyle()
                    passwordField
                        .textContentType(Self.isUITest ? nil : (mode == .signIn ? .password : .newPassword))
                        .focused($focus, equals: .password)
                        .submitLabel(mode == .signIn ? .go : .next)
                        .onSubmit { mode == .signIn ? submit() : (focus = .repeated) }
                        .accessibilityIdentifier("auth-password")
                        .fieldStyle()
                    if mode == .register {
                        SecureField("Passwort wiederholen", text: $repeated)
                            .textContentType(.newPassword)
                            .focused($focus, equals: .repeated)
                            .submitLabel(.go)
                            .onSubmit(submit)
                            .fieldStyle()
                    }
                }

                if let message {
                    Text(message).font(.subheadline).foregroundStyle(.danger)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("auth-error")
                }
                if let notice {
                    Text(notice).font(.subheadline).foregroundStyle(.herb)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button(action: submit) {
                    if isBusy { ProgressView().tint(.onAccent) } else {
                        Text(mode == .signIn ? "Anmelden" : "Konto anlegen")
                    }
                }
                .buttonStyle(.primary)
                .disabled(isBusy || email.isEmpty || password.isEmpty)
                .accessibilityIdentifier("auth-submit")

                Button(mode == .signIn ? "Noch kein Konto? Registrieren" : "Schon ein Konto? Anmelden") {
                    withAnimation { mode = mode == .signIn ? .register : .signIn }
                    message = nil
                    notice = nil
                }
                .accessibilityIdentifier("auth-toggle")
                if mode == .signIn {
                    Button("Passwort vergessen?", action: resetPassword)
                        .font(.subheadline)
                        .disabled(isBusy)
                }
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .paperScreen()
    }

    /// The password field. In UI tests it is a plain field: a secure field makes the system
    /// offer to save the password afterwards, in a dialog that swallows the test's taps.
    @ViewBuilder private var passwordField: some View {
        if Self.isUITest {
            TextField("Passwort", text: $password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        } else {
            SecureField("Passwort", text: $password)
        }
    }

    private func submit() {
        let address = email.trimmingCharacters(in: .whitespaces)
        guard !address.isEmpty, !password.isEmpty else { return }
        if mode == .register, password != repeated {
            message = String(localized: "Die Passwörter stimmen nicht überein.")
            return
        }
        isBusy = true
        message = nil
        notice = nil
        Task {
            do {
                if mode == .signIn {
                    try await session.signIn(email: address, password: password)
                } else {
                    try await session.signUp(email: address, password: password)
                }
            } catch {
                // The typed address stays, so a mistyped password is one field to fix.
                message = mode == .signIn
                    ? String(localized: "Anmeldung fehlgeschlagen. Prüfe E-Mail und Passwort.")
                    : String(localized: "Das Konto konnte nicht angelegt werden.")
                password = ""
                repeated = ""
            }
            isBusy = false
        }
    }

    private func resetPassword() {
        let address = email.trimmingCharacters(in: .whitespaces)
        guard !address.isEmpty else {
            message = String(localized: "Gib zuerst deine E-Mail-Adresse ein.")
            return
        }
        isBusy = true
        Task {
            do {
                try await session.sendPasswordReset(to: address)
                notice = String(localized: "Wir haben dir eine E-Mail zum Zurücksetzen geschickt.")
                message = nil
            } catch {
                message = String(localized: "Die E-Mail konnte nicht gesendet werden.")
            }
            isBusy = false
        }
    }
}

extension View {
    /// The look of a text field the app draws itself.
    func fieldStyle() -> some View {
        padding(.horizontal, 14)
            .frame(minHeight: 52)
            .background(.surface, in: .field)
            .overlay { RoundedRectangle.field.strokeBorder(.line) }
    }
}
