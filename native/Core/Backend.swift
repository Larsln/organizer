import Foundation
import Supabase

/// A row sent to the database, with JSON values.
typealias Row = [String: AnyJSON]

/// The connection to the Supabase backend.
enum Backend {
    static let client: SupabaseClient = {
        let info = Bundle.main.infoDictionary ?? [:]
        let url = URL(string: info["BackendURL"] as? String ?? "") ?? URL(string: "http://localhost:8100")!
        return SupabaseClient(
            supabaseURL: url,
            supabaseKey: info["BackendKey"] as? String ?? "",
            options: SupabaseClientOptions(db: .init(decoder: decoder))
        )
    }()

    /// Reads rows as the database names them (`container_number` becomes `containerNumber`) and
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

    /// The id of the signed-in person.
    static var userID: UUID? { client.auth.currentUser?.id }

    /// The id of the signed-in person as the database wants it; throws when nobody is signed in.
    static func requireUserID() throws -> AnyJSON {
        guard let id = userID else { throw BackendError.notSignedIn }
        return .string(id.uuidString.lowercased())
    }
}

enum BackendError: Error {
    case notSignedIn
    case notFound
}

/// Timestamps and calendar days as Postgres writes them.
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

    /// A date as a calendar day for a `date` column.
    static func dayText(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

extension AnyJSON {
    /// A string, or null when the value is missing.
    static func optional(_ text: String?) -> AnyJSON { text.map(AnyJSON.string) ?? .null }
}
