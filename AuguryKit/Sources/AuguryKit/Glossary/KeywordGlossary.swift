import Foundation

/// Plain-language explanations of the core weapon keywords, written for
/// Augury in our own words (not the rulebook's text). Based on the
/// 11th edition core rules as summarised in Dec 2026; check against the
/// current rules if something looks off.
public enum KeywordGlossary {

    public struct Explanation: Equatable, Sendable {
        /// e.g. "Sustained Hits 2".
        public let title: String
        public let body: String
    }

    /// Explanation for a keyword as it appears on a weapon, with its number
    /// and any target restriction filled in. Nil for keywords we don't know
    /// (faction-specific ones).
    public static func explain(_ keyword: WeaponKeyword) -> Explanation? {
        let name = keyword.name.uppercased()
        let value = keyword.value

        var entry: (title: String, body: String)?
        if name.hasPrefix("ANTI-") {
            let target = String(name.dropFirst("ANTI-".count))
            let roll = value ?? "X+"
            entry = (
                "Anti-\(target.capitalized) \(roll)",
                "Against a unit with the \(target) keyword, an unmodified wound roll of \(roll) counts as a critical wound, even if it wouldn't normally wound."
            )
        } else if let template = templates[name] {
            // A plain [BLAST] or [CLEAVE] means 1; other numbered keywords
            // always come with their number.
            let x = value ?? (["BLAST", "CLEAVE"].contains(name) ? "1" : "X")
            let title = value == nil
                ? template.title.replacingOccurrences(of: " {x}", with: "")
                : template.title.replacingOccurrences(of: "{x}", with: x)
            entry = (title, template.body.replacingOccurrences(of: "{x}", with: x))
        }

        guard var found = entry else { return nil }
        if let condition = keyword.condition {
            found.body += " Only applies when the target is \(condition)."
        }
        return Explanation(title: found.title, body: found.body)
    }

    public static func isKnown(_ keyword: WeaponKeyword) -> Bool {
        explain(keyword) != nil
    }

    /// `{x}` is replaced with the keyword's number.
    static let templates: [String: (title: String, body: String)] = [
        "ASSAULT": (
            "Assault",
            "The unit can still shoot this weapon after Advancing this turn, but only its Assault weapons."
        ),
        "BLAST": (
            "Blast {x}",
            "Add {x} attack dice for every 5 models in the target unit (round down). Can't be fired at a unit that's in Engagement Range of your models."
        ),
        "CLOSE-QUARTERS": (
            "Close-Quarters",
            "Can be fired while the unit is in Engagement Range, but only at units it's engaged with. Each model (other than Monsters and Vehicles) fires either its Close-Quarters weapons or its other guns, not both."
        ),
        "PISTOL": (
            "Pistol",
            "Older name for Close-Quarters. Can be fired while in Engagement Range, only at units the bearer is engaged with. Each model (other than Monsters and Vehicles) fires either its Pistols or its other guns, not both."
        ),
        "HEAVY": (
            "Heavy",
            "+1 to hit when shooting if the unit isn't in Engagement Range, wasn't set up on the battlefield this turn, and no model in it moved more than 3\"."
        ),
        "IGNORES COVER": (
            "Ignores Cover",
            "The target gets no benefit of cover against these attacks, including cover from abilities like Stealth."
        ),
        "INDIRECT FIRE": (
            "Indirect Fire",
            "Can target units the shooter can't see. Against an unseen target: it always has cover, hit rolls can't be re-rolled, and only unmodified 6s hit. If the unit stayed still and a friendly unit can see the target, 4+ hits instead."
        ),
        "PRECISION": (
            "Precision",
            "When attacking a unit with a visible Character, you can have these attacks hit that Character instead of the rest of the unit."
        ),
        "RAPID FIRE": (
            "Rapid Fire {x}",
            "Add {x} attack dice when the target is within half this weapon's range."
        ),
        "TORRENT": (
            "Torrent",
            "Every attack hits automatically, with no hit roll. Because nothing is rolled, these never count as critical hits, so Lethal Hits and Sustained Hits don't trigger."
        ),
        "ONE SHOT": (
            "One Shot",
            "This weapon can only be used once per battle."
        ),
        "CLEAVE": (
            "Cleave {x}",
            "If all of this weapon's attacks go into one unit, add {x} attack dice for every 5 models in that unit (round down). Splitting attacks loses the bonus."
        ),
        "EXTRA ATTACKS": (
            "Extra Attacks",
            "Used in addition to the model's other melee weapon, not instead of it."
        ),
        "LANCE": (
            "Lance",
            "+1 to the wound roll if the attacking unit made a charge move this turn."
        ),
        "LETHAL HITS": (
            "Lethal Hits",
            "On a critical hit (unmodified 6 to hit), you may choose to have the attack wound automatically. If you do, there's no wound roll, so it can't score a critical wound."
        ),
        "SUSTAINED HITS": (
            "Sustained Hits {x}",
            "Each critical hit (unmodified 6 to hit) scores {x} extra hits."
        ),
        "TWIN-LINKED": (
            "Twin-linked",
            "You can re-roll the wound roll."
        ),
        "DEVASTATING WOUNDS": (
            "Devastating Wounds",
            "On a critical wound, no save is made: the attack instead deals mortal wounds equal to its Damage, which can only affect one model. Feel No Pain still applies."
        ),
        "MELTA": (
            "Melta {x}",
            "Add {x} to Damage when the target is within half this weapon's range."
        ),
        "HAZARDOUS": (
            "Hazardous",
            "After the unit finishes its attacks, roll a D6 for each Hazardous weapon used. Each 1 or 2 deals 1 mortal wound to the unit (3 if every model in it is a Monster or Vehicle)."
        ),
        "PSYCHIC": (
            "Psychic",
            "A psychic attack. You can ignore any or all modifiers to its BS/WS and hit roll."
        ),
    ]
}
