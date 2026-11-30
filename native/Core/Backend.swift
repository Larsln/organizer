import Foundation
import Security

/// A JSON value sent to the server.
enum JSON: Codable, Sendable, Equatable {
    case string(String)
    case integer(Int)
    case double(Double)
    case bool(Bool)
    case array([JSON])
    case object([String: JSON])
    case null

    /// A string, or null when the value is missing.
    static func optional(_ text: String?) -> JSON { text.map(JSON.string) ?? .null }

    static func strings(_ values: [String]) -> JSON { .array(values.map(JSON.string)) }

    /// Reads a value back that the device stored until it could send it.
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .integer(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSON].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSON].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .integer(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }
}

/// The body of a request, with the names the server uses.
typealias Row = [String: JSON]

enum BackendError: Error, Equatable {
    /// Nobody is signed in, or the server no longer accepts the token.
    case notSignedIn
    case notFound
    case forbidden
    /// The server refused the input; the text says why, in the person's language.
    case invalid(String)
    case unreachable
    case server(Int)
}

/// The connection to the Organizer server: a JSON API with a token per device.
enum Backend {
    /// Posted when the server no longer accepts the token.
    static let signedOutNotification = Notification.Name("BackendSignedOut")

    private static let state = State()

    /// The server the app was built for, if any; people can name another one when they sign in.
    /// A build for everyone names none: every household runs on a server of its choice.
    private static let builtInServer: URL? = {
        // UI tests start with `--no-server` to see the app as someone who just installed it.
        guard !ProcessInfo.processInfo.arguments.contains("--no-server") else { return nil }
        let text = Bundle.main.infoDictionary?["BackendURL"] as? String ?? ""
        return text.isEmpty ? nil : URL(string: text)
    }()

    static let defaultServer = builtInServer ?? URL(string: "http://localhost:8300")!

    /// False until the app knows which server to talk to.
    static var hasServer: Bool { builtInServer != nil || state.read { $0.server } != nil }

    /// Forgets the server the person named.
    static func forgetServer() { state.write { $0.server = nil } }

    /// How long a request waits for the server to say anything.
    static let defaultTimeout: TimeInterval = 20
    /// Changes and the sync wait less: without an answer the device goes on offline.
    static let changeTimeout: TimeInterval = 10

    /// Tests start the app with `--offline` to see it work without a server.
    private static let isCutOff = ProcessInfo.processInfo.arguments.contains("--offline")

    static var server: URL {
        get { state.read { $0.server } ?? defaultServer }
        set { state.write { $0.server = newValue } }
    }

    static var token: String? {
        get { state.read { $0.token } }
        set { state.write { $0.token = newValue } }
    }

    /// The id of the signed-in person.
    static var userID: Int? {
        get { state.read { $0.userID } }
        set { state.write { $0.userID = newValue } }
    }

    /// Reads answers as the server names them (`household_id` becomes `householdId`) and
    /// timestamps with or without fractions of a second.
    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = Timestamps.parse(text) { return date }
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath, debugDescription: "Not a timestamp: \(text)"))
        }
        return decoder
    }()

    // MARK: Requests

    /// Reads something the server wraps in `data`.
    static func get<Value: Decodable & Sendable>(_ path: String, query: [String: String] = [:]) async throws -> Value {
        try await decode(Envelope<Value>.self, from: perform("GET", path, query: query)).data
    }

    /// Reads an answer that is not wrapped in `data`.
    static func getPlain<Value: Decodable & Sendable>(
        _ path: String, query: [String: String] = [:], timeout: TimeInterval = defaultTimeout
    ) async throws -> Value {
        try await decode(Value.self, from: perform("GET", path, query: query, timeout: timeout))
    }

    /// Sends a change and reads what the server made of it.
    static func send<Value: Decodable & Sendable>(_ method: String, _ path: String, _ body: Row = [:]) async throws -> Value {
        try await decode(Envelope<Value>.self, from: perform(method, path, body: body)).data
    }

    /// Sends a change whose answer is not needed.
    static func run(_ method: String, _ path: String, _ body: Row = [:], query: [String: String] = [:]) async throws {
        _ = try await perform(method, path, query: query, body: body)
    }

    /// Sends a change and reads an answer that is not wrapped in `data`.
    static func sendPlain<Value: Decodable & Sendable>(
        _ method: String, _ path: String, _ body: Row = [:], server: URL? = nil
    ) async throws -> Value {
        try await decode(Value.self, from: perform(method, path, body: body, server: server))
    }

    /// Sends a change under a key and hands back the raw answer.
    ///
    /// The server carries a change out once per key, however often it arrives; so a change whose
    /// answer got lost can simply be sent again. With a photo the body goes up as a form, its
    /// values as text fields next to the file.
    static func deliver(
        _ method: String, _ path: String, query: [String: String] = [:], body: Row = [:], key: String,
        jpeg: Data? = nil
    ) async throws -> Data {
        var request = try request(method, path, query: query)
        request.timeoutInterval = changeTimeout
        request.setValue(key, forHTTPHeaderField: "Idempotency-Key")
        if let jpeg {
            let boundary = "organizer-\(UUID().uuidString)"
            var form = Data()
            for (name, value) in body.sorted(by: { $0.key < $1.key }) {
                guard case .string(let text) = value else { continue }
                form.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(text)\r\n".utf8))
            }
            form.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"photo.jpg\"\r\n".utf8))
            form.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
            form.append(jpeg)
            form.append(Data("\r\n--\(boundary)--\r\n".utf8))
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            request.httpBody = form
        } else if method != "GET" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        return try await load(request)
    }

    private static func perform(
        _ method: String, _ path: String, query: [String: String] = [:], body: Row? = nil, server: URL? = nil,
        timeout: TimeInterval = defaultTimeout
    ) async throws -> Data {
        var request = try request(method, path, query: query, server: server)
        request.timeoutInterval = timeout
        if let body, method != "GET" {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        return try await load(request)
    }

    private static func request(
        _ method: String, _ path: String, query: [String: String] = [:], server: URL? = nil
    ) throws -> URLRequest {
        let base = (server ?? self.server).appending(path: "api/v1").appending(path: path)
        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else { throw BackendError.unreachable }
        if !query.isEmpty {
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else { throw BackendError.unreachable }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = defaultTimeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(Locale.preferredLanguages.prefix(3).joined(separator: ", "), forHTTPHeaderField: "Accept-Language")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        return request
    }

    private static func load(_ request: URLRequest) async throws -> Data {
        if isCutOff { throw BackendError.unreachable }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw BackendError.unreachable
        }
        guard let http = response as? HTTPURLResponse else { throw BackendError.unreachable }
        switch http.statusCode {
        case 200..<300:
            return data
        case 401:
            if request.value(forHTTPHeaderField: "Authorization") != nil {
                token = nil
                NotificationCenter.default.post(name: signedOutNotification, object: nil)
            }
            throw BackendError.notSignedIn
        case 403:
            throw BackendError.forbidden
        case 404:
            throw BackendError.notFound
        case 422:
            let refusal = try? JSONDecoder().decode(Refusal.self, from: data)
            throw BackendError.invalid(refusal?.message ?? "")
        default:
            throw BackendError.server(http.statusCode)
        }
    }

    private static func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw BackendError.server(0)
        }
    }

    private struct Envelope<Value: Decodable & Sendable>: Decodable, Sendable {
        let data: Value
    }

    private struct Refusal: Decodable {
        let message: String
    }

    // MARK: What the device remembers

    /// The server address, the token and who it belongs to. The token lives in the keychain.
    private final class State: @unchecked Sendable {
        struct Values {
            var server: URL?
            var token: String?
            var userID: Int?
        }

        private let lock = NSLock()
        private var values: Values

        private static let serverKey = "server_url"
        private static let userKey = "user_id"

        init() {
            let defaults = UserDefaults.standard
            values = Values(
                server: defaults.string(forKey: Self.serverKey).flatMap(URL.init(string:)),
                token: Keychain.read(),
                userID: defaults.object(forKey: Self.userKey) as? Int)
        }

        func read<Value>(_ body: (Values) -> Value) -> Value {
            lock.lock()
            defer { lock.unlock() }
            return body(values)
        }

        func write(_ change: (inout Values) -> Void) {
            lock.lock()
            let before = values
            change(&values)
            let after = values
            lock.unlock()

            let defaults = UserDefaults.standard
            if before.server != after.server { defaults.set(after.server?.absoluteString, forKey: Self.serverKey) }
            if before.userID != after.userID { defaults.set(after.userID, forKey: Self.userKey) }
            if before.token != after.token { Keychain.store(after.token) }
        }
    }

    private enum Keychain {
        private static var query: [String: Any] {
            [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: "de.larsln.organizer.api-token",
                kSecAttrAccount as String: "token",
            ]
        }

        static func read() -> String? {
            var query = query
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: CFTypeRef?
            guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
                return nil
            }
            return String(data: data, encoding: .utf8)
        }

        static func store(_ token: String?) {
            SecItemDelete(query as CFDictionary)
            guard let token else { return }
            var item = query
            item[kSecValueData as String] = Data(token.utf8)
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            SecItemAdd(item as CFDictionary, nil)
        }
    }
}

/// Timestamps and calendar days as the server writes them.
enum Timestamps {
    static func parse(_ text: String) -> Date? {
        if let date = try? Date(text, strategy: .iso8601.year().month().day().time(includingFractionalSeconds: true).timeZone(separator: .colon)) {
            return date
        }
        if let date = try? Date(text, strategy: .iso8601) { return date }
        return day(text)
    }

    /// A calendar day (`2027-03-14`) at the start of that day in the current time zone.
    static func day(_ text: String) -> Date? {
        let parts = text.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// A date as a calendar day.
    static func dayText(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
