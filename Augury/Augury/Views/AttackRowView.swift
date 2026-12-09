import SwiftUI
import AuguryKit

/// One weapon line: what it is, how many the unit has, the total attacks
/// to roll, its stats, and tappable keyword tags.
struct AttackRowView: View {
    let row: AttackRow
    let showsCarriers: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(row.weaponName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.primaryText)
                if let profile = row.profileName {
                    Text(profile)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
                Spacer(minLength: 8)
                if row.weaponCount > 1 {
                    Text("×\(row.weaponCount)")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.secondaryText)
                }
            }

            if showsCarriers {
                Text(row.carrierLabel)
                    .font(.caption)
                    .foregroundStyle(Theme.quietText)
            }

            HStack(spacing: 6) {
                if let range = row.profile.range {
                    StatBox(label: "Range", value: rangeText(range))
                }
                StatBox(label: "Attacks", value: row.totalAttacks)
                StatBox(label: row.profile.type == .melee ? "WS" : "BS",
                        value: row.profile.skill.map { "\($0)+" } ?? "N/A")
                StatBox(label: "S", value: row.profile.strength)
                StatBox(label: "AP", value: "\(row.profile.armourPenetration)")
                StatBox(label: "D", value: row.profile.damage)
            }

            if !row.profile.keywords.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(row.profile.keywords, id: \.raw) { keyword in
                        KeywordChip(keyword: keyword)
                    }
                }
            }

            if let notes = row.profile.notes {
                Text(notes)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }

            if row.isAlternative {
                Text("One of this weapon's profiles: pick one each time it attacks.")
                    .font(.caption)
                    .foregroundStyle(Theme.quietText)
            }
        }
        .padding(12)
        .background(Theme.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
    }

    private func rangeText(_ range: String) -> String {
        range.hasSuffix("\"") ? range : "\(range)\""
    }
}

/// A keyword tag. Tap it for a short explanation; tap anywhere else to close it.
struct KeywordChip: View {
    let keyword: WeaponKeyword
    @State private var showing = false

    private var explanation: KeywordGlossary.Explanation? {
        KeywordGlossary.explain(keyword)
    }

    var body: some View {
        Button {
            showing = true
        } label: {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(explanation == nil ? Theme.secondaryText : Theme.primaryText)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Theme.raised, in: Capsule())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showing) {
            VStack(alignment: .leading, spacing: 6) {
                Text(explanation?.title ?? label)
                    .font(.headline)
                Text(explanation?.body ?? "No explanation for this one yet. It's probably a faction-specific rule: check the datasheet.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding()
            .frame(idealWidth: 300, maxWidth: 340)
            .presentationCompactAdaptation(.popover)
        }
    }

    /// "[SUSTAINED HITS 1]", "[LETHAL HITS: VEHICLE]".
    private var label: String {
        var text = keyword.name
        if let value = keyword.value { text += " \(value)" }
        if let condition = keyword.condition { text += ": \(condition)" }
        return "[\(text)]"
    }
}

/// Lays children out left to right, wrapping onto new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + spacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
