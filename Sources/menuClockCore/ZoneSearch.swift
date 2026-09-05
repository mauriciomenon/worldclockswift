import Foundation

/// One ranked offline match for a zone query.
public struct ZoneSearchHit: Hashable, Sendable {
    public let identifier: String
    /// 0 = exact (alias or city), 1 = prefix, 2 = contains.
    public let score: Int
    /// Display-ready city name that matched (alias or city part).
    public let matchedName: String
}

/// Offline zone lookup over IANA identifiers plus a curated exonym table
/// (pt/en/es: Pequim->Asia/Shanghai, Londres->Europe/London, ...). Pure and
/// synchronous; the online service is enrichment only.
///
/// Matching folds case and diacritics. Ranking: exact alias/city beats
/// prefix beats contains; ties break alphabetically by identifier.
public enum ZoneSearch {
    /// Folds case, diacritics and identifier separators for comparison.
    public static func fold(_ string: String) -> String {
        string.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
    }

    static func cityPart(_ identifier: String) -> String {
        identifier.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") }
            ?? identifier
    }

    static func titleCased(_ folded: String) -> String {
        folded.split(separator: " ").map { word in
            word.prefix(1).uppercased() + word.dropFirst()
        }.joined(separator: " ")
    }

    /// Candidates are the system zones plus every zone referenced by the
    /// alias table (some famous zones are absent from knownTimeZoneIdentifiers
    /// on newer macOS builds).
    static var candidateIdentifiers: [String] {
        var candidates = Set(TimeZone.knownTimeZoneIdentifiers)
        candidates.formUnion(aliases.keys)
        return candidates.filter { TimeZone(identifier: $0) != nil }.sorted()
    }

    public static func search(_ rawQuery: String, limit: Int = 5) -> [ZoneSearchHit] {
        let query = fold(rawQuery)
        guard !query.isEmpty else { return [] }

        var hits: [ZoneSearchHit] = []
        for identifier in candidateIdentifiers {
            let foldedIdentifier = fold(identifier)
            let city = fold(cityPart(identifier))
            let aliasList = aliases[identifier] ?? []

            var score = 3
            var matchedName = cityPart(identifier)
            if city == query || foldedIdentifier == query {
                score = 0
            } else if let alias = aliasList.first(where: { fold($0) == query }) {
                score = 0
                matchedName = titleCased(fold(alias))
            } else if city.hasPrefix(query) {
                score = 1
            } else if let alias = aliasList.first(where: { fold($0).hasPrefix(query) }) {
                score = 1
                matchedName = titleCased(fold(alias))
            } else if foldedIdentifier.contains(query) || city.contains(query) {
                score = 2
            } else if let alias = aliasList.first(where: { fold($0).contains(query) }) {
                score = 2
                matchedName = titleCased(fold(alias))
            }

            if score <= 2 {
                hits.append(ZoneSearchHit(
                    identifier: identifier, score: score, matchedName: matchedName
                ))
            }
        }

        return hits
            .sorted { left, right in
                if left.score != right.score { return left.score < right.score }
                return left.identifier < right.identifier
            }
            .prefix(limit)
            .map { $0 }
    }

    /// Curated exonyms. Only names that differ from the identifier's city
    /// part are needed ("Curitiba" already matches America/Curitiba).
    static let aliases: [String: [String]] = [
        // Asia
        "Asia/Shanghai": ["pequim", "beijing", "pekin", "peking", "xangai"],
        "Asia/Tokyo": ["toquio", "tokio"],
        "Asia/Seoul": ["seul"],
        "Asia/Kolkata": ["mumbai", "bombay", "nova deli", "new delhi", "delhi"],
        "Asia/Guangzhou": ["canton", "cantao"],
        "Asia/Ho_Chi_Minh": ["saigon", "ho chi minh"],
        "Asia/Ulaanbaatar": ["ulan bator"],
        "Asia/Yangon": ["rangoon"],
        "Asia/Jakarta": ["jacarta"],
        "Asia/Riyadh": ["riade"],
        "Asia/Kathmandu": ["katmandu"],
        "Asia/Colombo": ["colombo"],
        "Asia/Tehran": ["teera", "teerao"],
        "Asia/Amman": ["amman"],
        "Asia/Jerusalem": ["jerusalem", "jerusalen"],
        "Asia/Taipei": ["taipei", "taipei"],
        "Asia/Macau": ["macau", "macao"],
        "Asia/Choibalsan": ["choibalsan"],
        // Europe
        "Europe/London": ["londres", "london"],
        "Europe/Moscow": ["moscou", "moscow"],
        "Europe/Vienna": ["viena", "vienna"],
        "Europe/Prague": ["praga", "prague"],
        "Europe/Rome": ["roma", "rome", "milao", "milan", "napoli", "napoles"],
        "Europe/Munich": ["munique", "munich", "frankfurt", "hamburg", "colonia", "cologne"],
        "Europe/Brussels": ["bruxelas", "brussels"],
        "Europe/Copenhagen": ["copenhague", "copenhagen", "oslo", "estocolmo", "stockholm"],
        "Europe/Helsinki": ["helsinki"],
        "Europe/Zurich": ["zurique", "zurich", "genebra", "geneva"],
        "Europe/Lisbon": ["lisboa", "lisbon", "porto"],
        "Europe/Madrid": ["madri", "madrid", "barcelona"],
        "Europe/Paris": ["paris"],
        "Europe/Kyiv": ["kiev", "kyiv"],
        "Europe/Bucharest": ["bucareste", "bucharest"],
        "Europe/Belgrade": ["belgrado", "belgrade"],
        "Europe/Sofia": ["sofia"],
        "Europe/Warsaw": ["varsovia", "warsaw"],
        "Europe/Budapest": ["budapeste", "budapest"],
        "Europe/Amsterdam": ["amsterdam", "amsterda"],
        "Europe/Dublin": ["dublin"],
        "Europe/Edinburgh": ["edinburgo", "edinburgh"],
        "Europe/Reykjavik": ["reiquiavique", "reykjavik"],
        "Europe/Athens": ["atenas", "athens"],
        "Europe/Monaco": ["monaco"],
        // Americas
        "America/New_York": ["nova york", "new york", "washington", "boston", "filadelfia", "philadelphia"],
        "America/Chicago": ["chicago", "dallas", "houston", "austin"],
        "America/Denver": ["denver", "albuquerque"],
        "America/Phoenix": ["phoenix"],
        "America/Los_Angeles": ["los angeles", "los angeles", "las vegas", "seattle", "san francisco", "sao francisco", "portland"],
        "America/Anchorage": ["anchorage", "alasca", "alaska"],
        "Pacific/Honolulu": ["honolulu", "hawaii", "havai"],
        "America/Toronto": ["toronto", "montreal", "ottawa"],
        "America/Vancouver": ["vancouver"],
        "America/Mexico_City": ["cidade do mexico", "mexico city", "mexico"],
        "America/Cancun": ["cancun"],
        "America/Havana": ["havana", "la habana"],
        "America/Panama": ["panama"],
        "America/Bogota": ["bogota", "bogota"],
        "America/Lima": ["lima"],
        "America/Caracas": ["caracas"],
        "America/Santiago": ["santiago"],
        "America/Montevideo": ["montevideu", "montevideo"],
        "America/La_Paz": ["la paz"],
        "America/Asuncion": ["assuncao", "asuncion"],
        "America/Guayaquil": ["guayaquil", "quito"],
        "America/Santo_Domingo": ["santo domingo"],
        "America/Sao_Paulo": ["sao paulo", "curitiba"],
        "America/Brasilia": ["brasilia"],
        "America/Fortaleza": ["fortaleza"],
        "America/Recife": ["recife"],
        "America/Salvador": ["salvador", "bahia"],
        "America/Manaus": ["manaus"],
        "America/Belem": ["belem"],
        "America/Cuiaba": ["cuiaba"],
        "America/Campo_Grande": ["campo grande"],
        "America/Porto_Velho": ["porto velho"],
        "America/Boa_Vista": ["boa vista"],
        "America/Macapa": ["macapa"],
        "America/Maceio": ["maceio"],
        "America/Araguaina": ["araguaina"],
        "America/Bahia": ["bahia"],
        "America/Noronha": ["fernando de noronha", "noronha"],
        "America/Santarem": ["santarem"],
        "America/Rio_Branco": ["rio branco"],
        // Africa
        "Africa/Cairo": ["cairo", "cairo"],
        "Africa/Lagos": ["lagos"],
        "Africa/Nairobi": ["nairobi"],
        "Africa/Johannesburg": ["joanesburgo", "johannesburg", "cidade do cabo", "cape town", "pretoria"],
        "Africa/Casablanca": ["casablanca", "rabat"],
        "Africa/Algiers": ["argel", "algiers"],
        "Africa/Tunis": ["tunez", "tunis"],
        "Africa/Tripoli": ["tripoli"],
        "Africa/Accra": ["acra", "accra"],
        "Africa/Addis_Ababa": ["adis abeba", "addis ababa"],
        "Africa/Dar_es_Salaam": ["dar es salaam"],
        "Africa/Kampala": ["kampala"],
        "Africa/Khartoum": ["cartum", "khartoum"],
        "Africa/Dakar": ["dakar"],
        "Africa/Abidjan": ["abidjan"],
        "Africa/Maputo": ["maputo"],
        "Africa/Luanda": ["luanda"],
        "Africa/Harare": ["harare", "salisbury"],
        "Africa/Lusaka": ["lusaka"],
        "Africa/Windhoek": ["windhoek"],
        "Africa/Monrovia": ["monrovia"],
        // Oceania
        "Australia/Sydney": ["sidnei", "sydney"],
        "Australia/Melbourne": ["melbourne"],
        "Australia/Brisbane": ["brisbane"],
        "Australia/Perth": ["perth"],
        "Australia/Adelaide": ["adelaide"],
        "Australia/Canberra": ["canberra"],
        "Australia/Hobart": ["hobart"],
        "Australia/Darwin": ["darwin"],
        "Pacific/Auckland": ["auckland"],
        "Pacific/Wellington": ["wellington"],
        "Pacific/Fiji": ["fiji", "fidji"],
        "Pacific/Tahiti": ["tahiti", "papeete"],
        "Pacific/Guam": ["guam"],
        "Pacific/Chatham": ["chatham"],
    ]
}
