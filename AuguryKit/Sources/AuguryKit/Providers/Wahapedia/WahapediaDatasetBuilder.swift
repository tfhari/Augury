import Foundation

/// Converts Wahapedia's export files into Augury's `Datasheet` type.
/// Column names are listed in docs/wahapedia-schema.md.
enum WahapediaDatasetBuilder {

    struct Files {
        var datasheets: String
        var models: String
        var wargear: String
        var costs: String
    }

    static func build(_ files: Files) -> [Datasheet] {
        let modelsByID = group(PipeCSV(files.models).rows)
        let wargearByID = group(PipeCSV(files.wargear).rows)
        let costsByID = group(PipeCSV(files.costs).rows)

        return PipeCSV(files.datasheets).rows.compactMap { row -> Datasheet? in
            guard let id = row.text("id"), let name = row.text("name") else { return nil }
            return Datasheet(
                id: id,
                name: HTMLText.plain(name),
                factionID: row.text("faction_id") ?? "",
                role: row.text("role"),
                isLegends: flag(row.text("legend")),
                models: (modelsByID[id] ?? []).compactMap(modelProfile),
                weapons: (wargearByID[id] ?? []).compactMap(weaponProfile),
                costs: unitCosts(costsByID[id] ?? []),
                damagedWounds: row.text("damaged_w"),
                damagedDescription: row.text("damaged_description").map(HTMLText.plain)
            )
        }
    }

    // MARK: - Rows

    static func modelProfile(_ row: [String: String]) -> ModelProfile? {
        guard let name = row.text("name") else { return nil }
        return ModelProfile(
            name: HTMLText.plain(name),
            move: row.text("M") ?? "-",
            toughness: integer(row.text("T")) ?? 0,
            save: row.text("Sv") ?? "-",
            invulnerableSave: invulnerable(row.text("inv_sv")),
            wounds: integer(row.text("W")) ?? 0,
            leadership: row.text("Ld") ?? "-",
            objectiveControl: integer(row.text("OC")) ?? 0
        )
    }

    static func weaponProfile(_ row: [String: String]) -> WeaponProfile? {
        guard let name = row.text("name") else { return nil }
        let type: WeaponType = row.text("type")?.lowercased() == "melee" ? .melee : .ranged
        let keywords = WeaponKeywordParser.parse(row.text("description"))
        return WeaponProfile(
            name: HTMLText.plain(name),
            type: type,
            range: type == .melee ? nil : row.text("range"),
            attacks: row.text("A") ?? "-",
            skill: integer(row.text("BS_WS")),
            strength: row.text("S") ?? "-",
            armourPenetration: integer(row.text("AP")) ?? 0,
            damage: row.text("D") ?? "-",
            keywords: keywords.keywords,
            notes: keywords.notes
        )
    }

    /// Rows with an empty cost are tier headings ("YOUR 3RD+ UNIT COSTS")
    /// for the priced rows under them.
    static func unitCosts(_ rows: [[String: String]]) -> [UnitCost] {
        var tier: String?
        var costs: [UnitCost] = []
        for row in rows {
            let description = row.text("description").map(HTMLText.plain) ?? ""
            if let points = integer(row.text("cost")) {
                costs.append(UnitCost(tier: tier, description: description, points: points))
            } else if !description.isEmpty {
                tier = description
            }
        }
        return costs
    }

    // MARK: - Helpers

    /// Rows grouped by datasheet_id, in `line` order.
    static func group(_ rows: [[String: String]]) -> [String: [[String: String]]] {
        var grouped: [String: [[String: String]]] = [:]
        for row in rows {
            guard let id = row.text("datasheet_id") else { continue }
            grouped[id, default: []].append(row)
        }
        for (id, list) in grouped {
            grouped[id] = list.sorted { (integer($0.text("line")) ?? 0) < (integer($1.text("line")) ?? 0) }
        }
        return grouped
    }

    /// "3+" → 3, "-2" → -2, "6\"" → 6, "-" → nil.
    static func integer(_ text: String?) -> Int? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        var digits = ""
        var index = trimmed.startIndex
        if index < trimmed.endIndex, trimmed[index] == "-" {
            digits = "-"
            index = trimmed.index(after: index)
        }
        while index < trimmed.endIndex, trimmed[index].isASCII, trimmed[index].isNumber {
            digits.append(trimmed[index])
            index = trimmed.index(after: index)
        }
        return Int(digits)
    }

    /// "5" or "5+" → "5+". Empty or "-" → nil.
    static func invulnerable(_ text: String?) -> String? {
        guard let value = integer(text), value > 0 else { return nil }
        return "\(value)+"
    }

    static func flag(_ text: String?) -> Bool {
        guard let text = text?.lowercased() else { return false }
        return ["true", "1", "yes"].contains(text)
    }
}
