import Foundation

/// Reads Wahapedia's export files: UTF-8, `|`-delimited, a header row,
/// and a trailing `|` on every row. Fields never contain `|` or newlines
/// (Wahapedia uses HTML like `<br>` inside text instead).
struct PipeCSV {
    let columns: [String]
    let rows: [[String: String]]

    init(_ text: String) {
        var lines = text
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .components(separatedBy: .newlines)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }

        guard !lines.isEmpty else {
            columns = []
            rows = []
            return
        }

        let header = lines.removeFirst()
        let columns = Self.fields(header).map { $0.trimmingCharacters(in: .whitespaces) }
        self.columns = columns

        rows = lines.map { line in
            let values = Self.fields(line)
            var row: [String: String] = [:]
            for (index, column) in columns.enumerated() where !column.isEmpty {
                row[column] = index < values.count ? values[index] : ""
            }
            return row
        }
    }

    /// Splits on `|` and drops the one empty field the trailing `|` creates.
    static func fields(_ line: String) -> [String] {
        var parts = line.components(separatedBy: "|")
        if line.hasSuffix("|") {
            parts.removeLast()
        }
        return parts
    }
}

extension Dictionary where Key == String, Value == String {
    /// Trimmed value, or nil when missing or empty.
    func text(_ column: String) -> String? {
        guard let value = self[column]?.trimmingCharacters(in: .whitespaces), !value.isEmpty else {
            return nil
        }
        return value
    }
}

enum HTMLText {
    /// Turns Wahapedia's small HTML fragments into plain text.
    static func plain(_ html: String) -> String {
        var text = html
            .replacingOccurrences(of: "<br>", with: "\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<br/>", with: "\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<br />", with: "\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        let entities = ["&nbsp;": " ", "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'"]
        for (entity, replacement) in entities {
            text = text.replacingOccurrences(of: entity, with: replacement)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
