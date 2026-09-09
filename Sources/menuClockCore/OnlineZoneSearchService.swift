// SPDX-License-Identifier: GPL-2.0
import Foundation
import os

/// A city found by the online geocoding service, mapped to an IANA zone.
public struct GeoSearchHit: Codable, Hashable, Sendable {
    public let name: String
    public let timezone: String
    public let country: String?
    public let admin1: String?
    public let population: Int?
}

/// Online city search enrichment (Open-Meteo geocoding: free, keyless, and
/// it returns each result's IANA time zone directly). Callers must treat
/// every thrown error the same way: drop the online results and keep the
/// offline ones — this service never surfaces connection noise to the UI.
public struct OnlineZoneSearchService: Sendable {
    public static let shared = OnlineZoneSearchService()

    private let session: URLSession
    private let logger = Logger(subsystem: LogInfo.subsystem, category: "geosearch")

    private static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 5
        configuration.timeoutIntervalForResource = 8
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }

    public init(session: URLSession? = nil) {
        self.session = session ?? Self.makeSession()
    }

    public func search(_ rawQuery: String, language: String = "pt") async throws -> [GeoSearchHit] {
        let query = rawQuery.trimmingCharacters(in: .whitespaces)
        guard query.count >= 2 else { return [] }

        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "10"),
            URLQueryItem(name: "language", value: language),
            URLQueryItem(name: "format", value: "json"),
        ]

        let (data, response) = try await session.data(from: components.url!)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            logger.error("Geocoding HTTP failure: \(String(describing: (response as? HTTPURLResponse)?.statusCode ?? -1))")
            throw URLError(.badServerResponse)
        }
        return try Self.parse(data)
    }

    /// Parsing split out for tests. Zones pruned from Apple's tzdata (e.g.
    /// America/Curitiba) canonicalize to the zone that carries their clock.
    static func parse(_ data: Data) throws -> [GeoSearchHit] {
        let decoded = try JSONDecoder().decode(GeoResponse.self, from: data)
        return (decoded.results ?? []).compactMap { dto in
            canonicalHit(
                name: dto.name, timezone: dto.timezone, country: dto.country,
                admin1: dto.admin1, population: dto.population
            )
        }
    }

    static func canonicalHit(
        name: String, timezone: String, country: String?, admin1: String?,
        population: Int? = nil
    ) -> GeoSearchHit? {
        if TimeZone(identifier: timezone) != nil {
            return GeoSearchHit(
                name: name, timezone: timezone, country: country,
                admin1: admin1, population: population
            )
        }
        guard let fallback = prunedZoneFallbacks[timezone],
              TimeZone(identifier: fallback) != nil else {
            return nil
        }
        return GeoSearchHit(
            name: name, timezone: fallback, country: country,
            admin1: admin1, population: population
        )
    }

    /// Famous zones Apple's tzdata no longer ships; their clocks are
    /// identical to the fallback's.
    static let prunedZoneFallbacks = [
        "America/Curitiba": "America/Sao_Paulo",
    ]
}

private struct GeoResponse: Codable {
    let results: [GeoHitDTO]?
}

private struct GeoHitDTO: Codable {
    let name: String
    let timezone: String
    let country: String?
    let admin1: String?
    let population: Int?

    var asHit: GeoSearchHit {
        GeoSearchHit(
            name: name, timezone: timezone, country: country,
            admin1: admin1, population: population
        )
    }
}
