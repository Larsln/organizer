import AuthenticationServices
import CryptoKit
import Foundation
import SwiftUI

/// What a server says about itself before anyone signs in.
struct ServerInfo: Decodable, Hashable, Sendable {
    let name: String
    /// Offered ways to sign in: `password` and, with an identity provider, `oidc`.
    var authMethods: [String]?
    var oidc: OIDCProvider?
    /// Whether people may create their own account.
    var registration: Bool?

    /// Servers from before single sign-on only know passwords.
    var offersPassword: Bool { authMethods?.contains("password") ?? true }

    var offersRegistration: Bool { offersPassword && (registration ?? true) }

    /// The provider to offer for single sign-on, if the server has one.
    var provider: OIDCProvider? { authMethods?.contains("oidc") == true ? oidc : nil }
}

/// The OpenID Connect provider of a server.
struct OIDCProvider: Decodable, Hashable, Sendable {
    /// Below this address lives the discovery document.
    let issuer: URL
    /// The client the app is registered as at the provider.
    let clientId: String
}

/// Why signing in at the provider did not work.
enum OIDCError: Error, Equatable {
    /// The provider or its discovery document could not be loaded.
    case providerUnreachable
    /// The provider came back with an error, or with an answer to another request.
    case authorizationFailed(String?)
    /// The provider did not hand out an ID token for the code.
    case tokenExchangeFailed
}

/// The endpoints of a provider, read from its discovery document.
struct OIDCEndpoints: Decodable, Equatable, Sendable {
    let authorizationEndpoint: URL
    let tokenEndpoint: URL
}

/// The proof key of the authorization code flow (RFC 7636).
struct PKCE: Equatable, Sendable {
    /// The secret sent when the code is exchanged.
    let verifier: String

    /// The hash of the verifier, sent with the first request.
    var challenge: String { Data(SHA256.hash(data: Data(verifier.utf8))).base64URL }

    init() { verifier = PKCE.random(bytes: 32) }

    init(verifier: String) { self.verifier = verifier }

    /// A URL-safe string made from random bytes.
    static func random(bytes count: Int) -> String {
        var generator = SystemRandomNumberGenerator()
        return Data((0..<count).map { _ in UInt8.random(in: .min ... .max, using: &generator) }).base64URL
    }
}

private extension Data {
    /// Base64 with the URL-safe alphabet and without padding.
    var base64URL: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// One attempt to sign in with the authorization code flow and PKCE.
struct OIDCRequest: Sendable {
    /// Where the provider sends the person back to; registered there as redirect URI.
    static let redirectURI = "putaway://oidc"
    static let callbackScheme = "putaway"

    let clientId: String
    let state: String
    let nonce: String
    let pkce: PKCE

    init(clientId: String, state: String = PKCE.random(bytes: 16), nonce: String = PKCE.random(bytes: 16), pkce: PKCE = PKCE()) {
        self.clientId = clientId
        self.state = state
        self.nonce = nonce
        self.pkce = pkce
    }

    /// The sign-in page to open in the browser.
    func authorizationURL(_ endpoints: OIDCEndpoints) -> URL {
        endpoints.authorizationEndpoint.appending(queryItems: [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "scope", value: "openid profile email"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "nonce", value: nonce),
            URLQueryItem(name: "code_challenge", value: pkce.challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ])
    }

    /// Reads the code from the address the provider sent the person back to, and checks that it
    /// answers this request.
    func code(from callback: URL) throws -> String {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let values = Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first })
        if let error = values["error"] {
            throw OIDCError.authorizationFailed(values["error_description"] ?? error)
        }
        guard values["state"] == state, let code = values["code"], !code.isEmpty else {
            throw OIDCError.authorizationFailed(nil)
        }
        return code
    }

    /// The request that exchanges the code for tokens.
    func tokenRequest(code: String, _ endpoints: OIDCEndpoints) -> URLRequest {
        let form = [
            ("grant_type", "authorization_code"),
            ("code", code),
            ("redirect_uri", Self.redirectURI),
            ("client_id", clientId),
            ("code_verifier", pkce.verifier),
        ]
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        var request = URLRequest(url: endpoints.tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = Data(form
            .map { "\($0)=\($1.addingPercentEncoding(withAllowedCharacters: allowed) ?? $1)" }
            .joined(separator: "&").utf8)
        return request
    }
}

/// Signs a person in at the provider of a server and hands back the ID token the server asks for.
@MainActor
struct OIDCSignIn {
    let provider: OIDCProvider

    private struct Tokens: Decodable { let idToken: String }

    /// Opens the provider's sign-in page in `browser`. Throws `CancellationError` when the
    /// person closes it.
    func idToken(using browser: WebAuthenticationSession) async throws -> String {
        let discovery = URLRequest(url: provider.issuer.appending(path: ".well-known/openid-configuration"))
        let endpoints: OIDCEndpoints = try await load(discovery, failure: .providerUnreachable)
        let request = OIDCRequest(clientId: provider.clientId)

        let callback: URL
        do {
            callback = try await browser.authenticate(
                using: request.authorizationURL(endpoints),
                callback: .customScheme(OIDCRequest.callbackScheme),
                additionalHeaderFields: [:])
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            throw CancellationError()
        } catch {
            throw OIDCError.authorizationFailed(nil)
        }

        let code = try request.code(from: callback)
        let tokens: Tokens = try await load(request.tokenRequest(code: code, endpoints), failure: .tokenExchangeFailed)
        return tokens.idToken
    }

    private func load<Value: Decodable>(_ request: URLRequest, failure: OIDCError) async throws -> Value {
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw failure }
            return try Backend.decoder.decode(Value.self, from: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw failure
        }
    }
}
