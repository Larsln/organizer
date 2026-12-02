import AuthenticationServices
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
    @State private var server = Backend.hasServer ? Backend.server.absoluteString : ""
    @State private var isEditingServer = false
    /// False right after installing: the app first has to learn which server it talks to.
    @State private var hasServer = Backend.hasServer
    /// How people sign in at the server; nil until it has answered.
    @State private var info: ServerInfo?
    @Environment(\.webAuthenticationSession) private var browser
    @FocusState private var focus: Field?

    private enum Field { case email, password, repeated, server }

    /// True when the app was started by the UI tests.
    private static let isUITest = ProcessInfo.processInfo.arguments.contains("--reset-session")

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: Symbol.box)
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(.onAccent)
                    .frame(width: 84, height: 84)
                    .glassEffect(.regular.tint(.accent), in: .rect(cornerRadius: 24, style: .continuous))
                    .padding(.top, 48)
                Text("Putaway").brandFont(size: 34, relativeTo: .largeTitle).foregroundStyle(.ink)
                if hasServer { account } else { serverSetup }
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .paperScreen()
        .task(id: hasServer) {
            if hasServer, info == nil { info = try? await session.serverInfo() }
        }
    }

    /// The first step after installing: naming the server that holds the inventory.
    @ViewBuilder private var serverSetup: some View {
        Text("Putaway speichert dein Inventar auf einem Server deiner Wahl, zum Beispiel bei dir zu Hause. Gib seine Adresse ein.")
            .font(.subheadline).foregroundStyle(.inkMuted)
            .multilineTextAlignment(.center)

        TextField("https://putaway.example.org", text: $server)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focus, equals: .server)
            .submitLabel(.go)
            .onSubmit(connect)
            .accessibilityIdentifier("auth-server")
            .fieldStyle()

        if let message {
            Text(message).font(.subheadline).foregroundStyle(.danger)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("auth-error")
        }

        Button(action: connect) {
            if isBusy { ProgressView().tint(.onAccent) } else { Text("Verbinden") }
        }
        .buttonStyle(.primary)
        .disabled(isBusy || server.trimmingCharacters(in: .whitespaces).isEmpty)
        .accessibilityIdentifier("auth-server-connect")

        VStack(spacing: 6) {
            Text("Noch keinen Server? Er läuft mit Docker auf einem eigenen Rechner; die Anleitung beschreibt die Schritte.")
                .font(.footnote).foregroundStyle(.inkMuted)
                .multilineTextAlignment(.center)
            Link("Anleitung öffnen", destination: Self.guide).font(.footnote.weight(.semibold))
        }
        .padding(.top, 12)
    }

    /// How to set up a server of one's own.
    private static let guide = URL(string: "https://github.com/Larsln/organizer/tree/master/backend#running-your-own-server")!

    /// Checks that an Organizer server answers at the typed address, then goes on to the account.
    private func connect() {
        guard !server.trimmingCharacters(in: .whitespaces).isEmpty, !isBusy else { return }
        isBusy = true
        message = nil
        Task {
            defer { isBusy = false }
            do {
                info = try await session.useServer(server)
                server = Backend.server.absoluteString
                withAnimation { hasServer = true }
            } catch {
                message = String(localized: "Unter dieser Adresse antwortet kein Putaway-Server.")
            }
        }
    }

    /// With passwords turned off on the server, the identity provider is the only way in.
    private var offersPassword: Bool { info?.offersPassword ?? true }

    /// Signing in or creating an account on the server the app knows.
    @ViewBuilder private var account: some View {
        Text(mode == .signIn || !offersPassword ? "Melde dich an, um dein Inventar zu öffnen." : "Lege ein Konto an.")
            .font(.subheadline).foregroundStyle(.inkMuted)

        if offersPassword {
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

        if offersPassword {
            Button(action: submit) {
                if isBusy { ProgressView().tint(.onAccent) } else {
                    Text(mode == .signIn ? "Anmelden" : "Konto anlegen")
                }
            }
            .buttonStyle(.primary)
            .disabled(isBusy || email.isEmpty || password.isEmpty)
            .accessibilityIdentifier("auth-submit")
        }

        if info?.provider != nil, mode == .signIn || !offersPassword {
            if offersPassword {
                Button("Mit Single Sign-on anmelden", action: signInAtProvider)
                    .buttonStyle(.secondary)
                    .disabled(isBusy)
                    .accessibilityIdentifier("auth-oidc")
            } else {
                Button(action: signInAtProvider) {
                    if isBusy { ProgressView().tint(.onAccent) } else { Text("Mit Single Sign-on anmelden") }
                }
                .buttonStyle(.primary)
                .disabled(isBusy)
                .accessibilityIdentifier("auth-oidc")
            }
        }

        if info?.offersRegistration ?? true {
            Button(mode == .signIn ? "Noch kein Konto? Registrieren" : "Schon ein Konto? Anmelden") {
                withAnimation { mode = mode == .signIn ? .register : .signIn }
                message = nil
                notice = nil
            }
            .accessibilityIdentifier("auth-toggle")
        }
        if mode == .signIn, offersPassword {
            Button("Passwort vergessen?", action: resetPassword)
                .font(.subheadline)
                .disabled(isBusy)
        }

        serverSection.padding(.top, 12)
    }

    /// Opens the sign-in page of the server's identity provider and signs in with what it confirms.
    private func signInAtProvider() {
        isBusy = true
        message = nil
        notice = nil
        Task {
            defer { isBusy = false }
            guard await confirmServer() else { return }
            guard let provider = info?.provider else {
                message = String(localized: "Dieser Server bietet kein Single Sign-on an.")
                return
            }
            do {
                let idToken = try await OIDCSignIn(provider: provider).idToken(using: browser)
                try await session.signIn(idToken: idToken)
            } catch is CancellationError {
                // The person closed the sign-in page.
            } catch OIDCError.providerUnreachable {
                message = String(localized: "Der Anmeldedienst ist nicht erreichbar.")
            } catch OIDCError.authorizationFailed(let reason) {
                message = reason ?? String(localized: "Die Anmeldung beim Anmeldedienst ist fehlgeschlagen.")
            } catch OIDCError.tokenExchangeFailed {
                message = String(localized: "Der Anmeldedienst hat die Anmeldung nicht bestätigt.")
            } catch BackendError.unreachable {
                message = String(localized: "Der Server ist nicht erreichbar.")
            } catch BackendError.invalid(let reason) where !reason.isEmpty {
                // The server says why, e.g. that a local account already uses the address.
                message = reason
            } catch {
                message = String(localized: "Die Anmeldung ist fehlgeschlagen.")
            }
        }
    }

    /// Which server the app talks to. Shown small: most people never change it.
    @ViewBuilder private var serverSection: some View {
        if isEditingServer {
            VStack(alignment: .leading, spacing: 8) {
                Text("Server").font(.subheadline.weight(.semibold)).foregroundStyle(.inkMuted)
                TextField("https://putaway.example.org", text: $server)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .server)
                    .submitLabel(.done)
                    .accessibilityIdentifier("auth-server")
                    .fieldStyle()
            }
        } else {
            Button {
                withAnimation { isEditingServer = true }
                focus = .server
            } label: {
                Text("Server: \(Backend.server.host() ?? server)")
                    .font(.footnote).foregroundStyle(.inkMuted)
            }
            .accessibilityIdentifier("auth-server-change")
        }
    }

    /// Makes sure the typed server answers before the account is sent to it.
    private func confirmServer() async -> Bool {
        guard isEditingServer, server != Backend.server.absoluteString else { return true }
        do {
            info = try await session.useServer(server)
            server = Backend.server.absoluteString
            return true
        } catch {
            message = String(localized: "Unter dieser Adresse antwortet kein Putaway-Server.")
            return false
        }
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
            defer { isBusy = false }
            guard await confirmServer() else { return }
            do {
                if mode == .signIn {
                    try await session.signIn(email: address, password: password)
                } else {
                    try await session.signUp(email: address, password: password)
                }
            } catch BackendError.unreachable {
                message = String(localized: "Der Server ist nicht erreichbar.")
            } catch {
                // The typed address stays, so a mistyped password is one field to fix.
                if case BackendError.invalid(let reason) = error, mode == .register, !reason.isEmpty {
                    message = reason
                } else {
                    message = mode == .signIn
                        ? String(localized: "Anmeldung fehlgeschlagen. Prüfe E-Mail und Passwort.")
                        : String(localized: "Das Konto konnte nicht angelegt werden.")
                }
                password = ""
                repeated = ""
            }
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
            guard await confirmServer() else {
                isBusy = false
                return
            }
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
        padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(.well, in: .field)
    }
}
