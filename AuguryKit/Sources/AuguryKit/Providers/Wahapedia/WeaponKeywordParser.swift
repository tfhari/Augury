import Foundation

/// Splits a weapon's keyword text into tags.
///
///     "LETHAL HITS: non-MONSTER/VEHICLE, Rapid Fire 1"
///       → LETHAL HITS (condition non-MONSTER/VEHICLE), RAPID FIRE 1
///     "BLAST 1, Torrent" → BLAST 1, TORRENT
///     "Anti-infantry 4+" → ANTI-INFANTRY 4+
///
/// Text that reads like a sentence instead of a list of keywords is
/// returned as `notes` so nothing is lost.
enum WeaponKeywordParser {

    struct Result: Equatable {
        var keywords: [WeaponKeyword]
        var notes: String?
    }

    static func parse(_ description: String?) -> Result {
        guard let description else { return Result(keywords: [], notes: nil) }
        let text = HTMLText.plain(description)
        if text.isEmpty { return Result(keywords: [], notes: nil) }

        let parts = text
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        // A keyword list is short phrases. A sentence means it's a rule written out.
        if parts.contains(where: looksLikeProse) {
            return Result(keywords: [], notes: text)
        }
        return Result(keywords: parts.map(keyword), notes: nil)
    }

    static func keyword(_ raw: String) -> WeaponKeyword {
        var body = raw
        var condition: String?
        if let colon = raw.firstIndex(of: ":") {
            body = String(raw[..<colon]).trimmingCharacters(in: .whitespaces)
            let rest = raw[raw.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            condition = rest.isEmpty ? nil : rest
        }

        var words = body.split(separator: " ").map(String.init)
        var value: String?
        if words.count > 1, let last = words.last, isValue(last) {
            value = last
            words.removeLast()
        }
        let name = words.joined(separator: " ").uppercased()
        return WeaponKeyword(name: name, value: value, condition: condition, raw: raw)
    }

    /// "1", "4+", "D3", "D6+1", "2D6".
    static func isValue(_ token: String) -> Bool {
        token.range(of: #"^(\d+\+?|\d*D\d+(\+\d+)?)$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func looksLikeProse(_ part: String) -> Bool {
        part.contains(".") || part.split(separator: " ").count > 6
    }
}
