import Foundation

/// Shared parser for the official app and New Recruit text exports.
///
/// Both formats have the same overall shape:
///
///     <list name> (<N> points)
///     <faction>
///     <detachment> (<N> Detachment Points)
///     <army disposition>
///     <battle size> (<N> points)
///
///     SECTION HEADING
///
///     <unit> (<N> points)
///       • ...wargear and model groups...
///
///     Exported with ...
///
/// They differ in how unit contents are indented:
/// - Official app: every line has a bullet. `•` for top-level items,
///   `◦` (indented further) for a model group's wargear.
/// - New Recruit: only the first line of a block has a bullet; the rest of
///   the block are indented continuation lines.
///
/// One indentation rule covers both: a bulleted line's level is
/// indent / 2, and an unbulleted continuation line's level is indent / 2 - 1.
enum RosterTextParser {

    struct LineItem: Equatable {
        let level: Int
        let text: String
    }

    struct Parenthetical {
        let head: String
        let inner: String
    }

    static func parse(_ text: String, format: RosterFormat) throws -> ParsedRoster {
        var roster = ParsedRoster(format: format)
        var headerLines: [String] = []
        var inHeader = true
        var currentRole: String?
        var currentUnit: ParsedUnit?
        var items: [LineItem] = []

        func flushUnit() {
            if var unit = currentUnit {
                buildUnit(&unit, from: items)
                roster.units.append(unit)
            }
            currentUnit = nil
            items = []
        }

        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            if line.hasPrefix("Exported with") {
                parseFooter(line, into: &roster)
                continue
            }

            if inHeader {
                if isSectionHeading(line) {
                    inHeader = false
                    currentRole = line
                } else {
                    headerLines.append(line)
                }
                continue
            }

            let isIndented = raw.first.map(isIndentCharacter) ?? false

            if !isIndented && isSectionHeading(line) {
                flushUnit()
                currentRole = line
                continue
            }

            if !isIndented,
               let paren = trailingParenthetical(line),
               paren.inner.lowercased().contains("point") {
                flushUnit()
                currentUnit = ParsedUnit(
                    name: paren.head,
                    points: firstInteger(in: paren.inner),
                    role: currentRole
                )
                continue
            }

            if currentUnit != nil, let item = lineItem(from: raw) {
                items.append(item)
            }
        }
        flushUnit()

        applyHeader(headerLines, to: &roster)

        if roster.units.isEmpty {
            throw RosterImportError.noUnitsFound
        }
        return roster
    }

    // MARK: - Header and footer

    static func applyHeader(_ lines: [String], to roster: inout ParsedRoster) {
        guard let first = lines.first else { return }

        if let paren = trailingParenthetical(first) {
            roster.name = paren.head
            roster.totalPoints = firstInteger(in: paren.inner)
        } else {
            roster.name = first
        }

        for line in lines.dropFirst() {
            if let paren = trailingParenthetical(line) {
                let inner = paren.inner.lowercased()
                if inner.contains("detachment point") {
                    roster.detachment = paren.head
                    roster.detachmentPoints = firstInteger(in: paren.inner)
                    continue
                }
                if inner.contains("point") {
                    roster.battleSize = paren.head
                    roster.pointsLimit = firstInteger(in: paren.inner)
                    continue
                }
            }
            if roster.faction == nil {
                roster.faction = line
            } else if roster.armyDisposition == nil {
                roster.armyDisposition = line
            } else {
                roster.unrecognizedHeaderLines.append(line)
            }
        }
    }

    /// "Exported with App Version: v2.8.1 (1), Data Version: v995"
    /// "Exported with New Recruit v39.10, Data Version: v2"
    static func parseFooter(_ line: String, into roster: inout ParsedRoster) {
        if let range = line.range(of: "Data Version:") {
            roster.dataVersion = String(line[range.upperBound...])
                .trimmingCharacters(in: .whitespaces)
        }
        let versionMarker = line.range(of: "App Version:") ?? line.range(of: "New Recruit ")
        if let range = versionMarker {
            let after = line[range.upperBound...]
            let version = after.split(separator: ",", maxSplits: 1).first.map(String.init) ?? String(after)
            roster.exporterVersion = version.trimmingCharacters(in: .whitespaces)
        }
    }

    // MARK: - Unit contents

    static func buildUnit(_ unit: inout ParsedUnit, from items: [LineItem]) {
        var index = 0
        while index < items.count {
            let item = items[index]

            // A nested line with no parent above it: keep it rather than drop it.
            if item.level >= 2 {
                let wargear = parseWargear(item.text)
                if unit.modelGroups.isEmpty {
                    unit.wargear.append(wargear)
                } else {
                    unit.modelGroups[unit.modelGroups.count - 1].wargear.append(wargear)
                }
                index += 1
                continue
            }

            if item.text.caseInsensitiveCompare("Warlord") == .orderedSame {
                unit.isWarlord = true
                index += 1
                continue
            }

            if let enhancements = enhancementNames(item.text) {
                unit.enhancements.append(contentsOf: enhancements)
                index += 1
                continue
            }

            var next = index + 1
            var children: [ParsedWargear] = []
            while next < items.count, items[next].level >= 2 {
                children.append(parseWargear(items[next].text))
                next += 1
            }

            let parsed = parseWargear(item.text)
            if children.isEmpty {
                unit.wargear.append(parsed)
            } else {
                unit.modelGroups.append(
                    ParsedModelGroup(count: parsed.count, name: parsed.name, wargear: children)
                )
            }
            index = next
        }
    }

    /// "Enhancements: A, B" (official app) or "Enhancement: A" (New Recruit).
    static func enhancementNames(_ text: String) -> [String]? {
        for prefix in ["Enhancements:", "Enhancement:"] where text.hasPrefix(prefix) {
            let rest = text.dropFirst(prefix.count)
            return rest
                .split(separator: ",")
                .map { stripBracketSuffix(String($0)).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
        return nil
    }

    /// "2x Blaster" → (2, "Blaster"). No count means 1.
    static func parseWargear(_ text: String) -> ParsedWargear {
        let cleaned = stripBracketSuffix(text).trimmingCharacters(in: .whitespaces)
        var digits = ""
        var index = cleaned.startIndex
        while index < cleaned.endIndex, cleaned[index].isASCII, cleaned[index].isNumber {
            digits.append(cleaned[index])
            index = cleaned.index(after: index)
        }
        if !digits.isEmpty, index < cleaned.endIndex,
           cleaned[index] == "x" || cleaned[index] == "\u{00D7}" {
            let afterX = cleaned.index(after: index)
            if afterX < cleaned.endIndex, cleaned[afterX] == " ", let count = Int(digits) {
                let name = cleaned[afterX...].trimmingCharacters(in: .whitespaces)
                return ParsedWargear(count: count, name: name)
            }
        }
        return ParsedWargear(count: 1, name: cleaned)
    }

    // MARK: - Line helpers

    static func lineItem(from raw: String) -> LineItem? {
        var indent = 0
        var index = raw.startIndex
        while index < raw.endIndex, isIndentCharacter(raw[index]) {
            indent += raw[index] == "\t" ? 2 : 1
            index = raw.index(after: index)
        }
        var rest = raw[index...]
        let level: Int
        if let first = rest.first, first == "\u{2022}" || first == "\u{25E6}" {
            rest = rest.dropFirst()
            level = max(1, indent / 2)
        } else {
            level = max(1, indent / 2 - 1)
        }
        let text = rest.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : LineItem(level: level, text: text)
    }

    static func isIndentCharacter(_ character: Character) -> Bool {
        character == " " || character == "\t" || character == "\u{00A0}"
    }

    /// All caps, has a letter, no parenthesis, no bullet: "OTHER DATASHEETS".
    static func isSectionHeading(_ line: String) -> Bool {
        guard line.contains(where: { $0.isLetter }) else { return false }
        if line.contains("(") { return false }
        if line.hasPrefix("\u{2022}") || line.hasPrefix("\u{25E6}") { return false }
        return line == line.uppercased()
    }

    /// "Prince Yriel (95 Points)" → head "Prince Yriel", inner "95 Points".
    static func trailingParenthetical(_ line: String) -> Parenthetical? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasSuffix(")"),
              let open = trimmed.range(of: "(", options: .backwards) else { return nil }
        let inner = String(trimmed[open.upperBound..<trimmed.index(before: trimmed.endIndex)])
        let head = String(trimmed[..<open.lowerBound]).trimmingCharacters(in: .whitespaces)
        return Parenthetical(head: head, inner: inner)
    }

    /// First number in the string, ignoring thousands commas: "1,995 Points" → 1995.
    static func firstInteger(in text: String) -> Int? {
        var digits = ""
        var started = false
        for character in text {
            if character.isASCII, character.isNumber {
                digits.append(character)
                started = true
            } else if character == "," && started {
                continue
            } else if started {
                break
            }
        }
        return Int(digits)
    }

    /// Drops a trailing "[25 pts]" style annotation.
    static func stripBracketSuffix(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasSuffix("]"), let open = trimmed.range(of: "[", options: .backwards) else {
            return trimmed
        }
        return String(trimmed[..<open.lowerBound]).trimmingCharacters(in: .whitespaces)
    }
}
