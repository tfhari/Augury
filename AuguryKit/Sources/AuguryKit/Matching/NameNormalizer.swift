import Foundation

/// Turns unit and wargear names into a comparison key, so the same thing
/// spelled differently by two apps matches:
/// "The Eye of Wrath" and "Eye of Wrath", "Shuriken Pistol" and "Shuriken pistol",
/// "Faolchú" and "Faolchu".
public enum NameNormalizer {

    /// Known spelling differences between exports and rules data, keyed and
    /// valued by normalized names. Choices made on the "pick the right one"
    /// screen will be stored separately, per user; this list is only for
    /// differences we know about up front.
    public static let aliases: [String: String] = [
        "channeler stones": "channeller stones",
        "corsair blaster": "blaster",
    ]

    public static func key(_ name: String) -> String {
        let folded = name
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
                     locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
        let spaced = String(folded.map { $0.isLetter || $0.isNumber ? $0 : " " })
        var words = spaced.split(separator: " ").map(String.init)
        if words.count > 1, words.first == "the" {
            words.removeFirst()
        }
        let joined = words.joined(separator: " ")
        return aliases[joined] ?? joined
    }

    public static func matches(_ a: String, _ b: String) -> Bool {
        key(a) == key(b)
    }
}
