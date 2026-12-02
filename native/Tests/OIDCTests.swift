import Foundation
import Testing
@testable import Organizer

/// Signing in at an identity provider: the authorization code flow with PKCE.
struct OIDCTests {
    private let endpoints = OIDCEndpoints(
        authorizationEndpoint: URL(string: "https://id.example.org/authorize")!,
        tokenEndpoint: URL(string: "https://id.example.org/token")!)

    private let request = OIDCRequest(
        clientId: "putaway", state: "state-1", nonce: "nonce-1",
        pkce: PKCE(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"))

    @Test func theChallengeMatchesTheExampleOfTheStandard() {
        #expect(request.pkce.challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    @Test func verifiersAreRandomAndURLSafe() {
        let first = PKCE()

        #expect(first != PKCE())
        #expect(first.verifier.count == 43)
        #expect(first.verifier.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") })
    }

    @Test func theSignInPageIsAskedWithEverythingTheFlowNeeds() throws {
        let url = request.authorizationURL(endpoints)
        let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        let values = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value) })

        #expect(url.host() == "id.example.org")
        #expect(values["response_type"] == "code")
        #expect(values["client_id"] == "putaway")
        #expect(values["redirect_uri"] == "putaway://oidc")
        #expect(values["scope"] == "openid profile email")
        #expect(values["state"] == "state-1")
        #expect(values["nonce"] == "nonce-1")
        #expect(values["code_challenge"] == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        #expect(values["code_challenge_method"] == "S256")
    }

    @Test func theCodeIsReadFromTheWayBack() throws {
        #expect(try request.code(from: URL(string: "putaway://oidc?code=abc&state=state-1")!) == "abc")
    }

    @Test func anAnswerToAnotherRequestIsRefused() {
        #expect(throws: OIDCError.authorizationFailed(nil)) {
            try request.code(from: URL(string: "putaway://oidc?code=abc&state=other")!)
        }
    }

    @Test func whatTheProviderRefusesIsPassedOn() {
        #expect(throws: OIDCError.authorizationFailed("Denied")) {
            try request.code(from: URL(string: "putaway://oidc?error=access_denied&error_description=Denied&state=state-1")!)
        }
    }

    @Test func theCodeIsExchangedWithTheVerifier() throws {
        let tokenRequest = request.tokenRequest(code: "a+b/c", endpoints)
        let body = try #require(tokenRequest.httpBody.flatMap { String(data: $0, encoding: .utf8) })

        #expect(tokenRequest.httpMethod == "POST")
        #expect(tokenRequest.url == endpoints.tokenEndpoint)
        #expect(body.contains("grant_type=authorization_code"))
        #expect(body.contains("code=a%2Bb%2Fc"))
        #expect(body.contains("redirect_uri=putaway%3A%2F%2Foidc"))
        #expect(body.contains("client_id=putaway"))
        #expect(body.contains("code_verifier=dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"))
    }

    @Test func aServerSaysHowPeopleSignIn() throws {
        let both = #"{"name":"Putaway","auth_methods":["password","oidc"],"oidc":{"issuer":"https://id.example.org/o/putaway/","client_id":"abc"},"registration":true}"#
        let onlyProvider = #"{"name":"Putaway","auth_methods":["oidc"],"oidc":{"issuer":"https://id.example.org/o/putaway/","client_id":"abc"},"registration":false}"#
        let old = #"{"name":"Putaway"}"#

        let first = try Backend.decoder.decode(ServerInfo.self, from: Data(both.utf8))
        #expect(first.provider?.clientId == "abc")
        #expect(first.offersPassword && first.offersRegistration)

        let second = try Backend.decoder.decode(ServerInfo.self, from: Data(onlyProvider.utf8))
        #expect(second.provider != nil)
        #expect(!second.offersPassword && !second.offersRegistration)

        let third = try Backend.decoder.decode(ServerInfo.self, from: Data(old.utf8))
        #expect(third.provider == nil)
        #expect(third.offersPassword && third.offersRegistration)
    }

    @Test func theDiscoveryDocumentIsRead() throws {
        let json = #"{"issuer":"https://id.example.org","authorization_endpoint":"https://id.example.org/authorize","token_endpoint":"https://id.example.org/token","jwks_uri":"https://id.example.org/jwks"}"#

        #expect(try Backend.decoder.decode(OIDCEndpoints.self, from: Data(json.utf8)) == endpoints)
    }
}
