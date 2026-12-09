import SwiftUI
import AuguryKit

/// Everything needed to play a unit: stat lines, the models still alive
/// (tap one to remove or restore it), and what the survivors can roll.
struct UnitCardView: View {
    @Environment(AppModel.self) private var model
    let unitID: UUID
    let side: ArmySide

    var body: some View {
        if let unit = model.unit(unitID, side: side) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    title(unit)
                    statLines(unit)
                    models(unit)
                    weapons(unit, .ranged, heading: "Ranged weapons")
                    weapons(unit, .melee, heading: "Melee weapons")
                    otherWargear(unit)
                }
                .padding(Theme.padding)
            }
            .background(Theme.background)
            .navigationTitle(unit.name)
            .navigationBarTitleDisplayMode(.inline)
        } else {
            EmptyStateView()
        }
    }

    // MARK: - Title

    private func title(_ unit: ArmyUnit) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(unit.name)
                    .font(.title.weight(.bold))
                    .foregroundStyle(Theme.primaryText)
                Spacer()
                if let points = unit.points {
                    Text("\(points) pts")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            HStack(spacing: 8) {
                if unit.isWarlord {
                    Badge(text: "Warlord", systemImage: "crown.fill")
                }
                ForEach(unit.enhancements, id: \.self) { enhancement in
                    Badge(text: enhancement, systemImage: "sparkles")
                }
                if unit.isDestroyed {
                    Badge(text: "Destroyed", systemImage: "xmark.octagon.fill")
                }
            }
        }
    }

    // MARK: - Stats

    @ViewBuilder
    private func statLines(_ unit: ArmyUnit) -> some View {
        let profiles = unit.distinctProfiles
        if !profiles.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(profiles, id: \.name) { profile in
                    VStack(alignment: .leading, spacing: 4) {
                        if profiles.count > 1 {
                            Text(profile.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.secondaryText)
                        }
                        HStack(spacing: 6) {
                            StatBox(label: "M", value: profile.move)
                            StatBox(label: "T", value: "\(profile.toughness)")
                            StatBox(label: "Sv", value: profile.save)
                            if let invulnerable = profile.invulnerableSave {
                                StatBox(label: "Inv", value: invulnerable)
                            }
                            StatBox(label: "W", value: "\(profile.wounds)")
                            StatBox(label: "Ld", value: profile.leadership)
                            StatBox(label: "OC", value: "\(profile.objectiveControl)")
                        }
                    }
                }
                if let wounds = unit.damagedWounds {
                    Text("Damaged at \(wounds) wounds: \(unit.damagedDescription ?? "")")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
    }

    // MARK: - Models

    @ViewBuilder
    private func models(_ unit: ArmyUnit) -> some View {
        if unit.models.count > 1 {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionHeading(text: "Models \(unit.aliveModels.count)/\(unit.models.count)")
                    Spacer()
                    Button {
                        model.removeOne(fromUnit: unit.id, side: side)
                    } label: {
                        Label("Remove one", systemImage: "minus.circle")
                    }
                    .disabled(unit.isDestroyed)
                    Button {
                        model.undo()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .disabled(!model.canUndo)
                    .accessibilityLabel("Undo")
                }
                .font(.subheadline)
                .tint(Theme.primaryText)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
                    ForEach(unit.models) { member in
                        ModelChip(member: member, showsName: unit.hasMixedModels) {
                            model.toggleModel(member.id, inUnit: unit.id, side: side)
                        }
                    }
                }
                Text("Tap a model to remove it. Tap again to bring it back.")
                    .font(.caption)
                    .foregroundStyle(Theme.quietText)
            }
        } else if let single = unit.models.first {
            HStack {
                Spacer()
                Button(single.isAlive ? "Mark destroyed" : "Bring back") {
                    model.toggleModel(single.id, inUnit: unit.id, side: side)
                }
                .font(.subheadline)
                .tint(Theme.secondaryText)
            }
        }
    }

    // MARK: - Weapons

    @ViewBuilder
    private func weapons(_ unit: ArmyUnit, _ type: WeaponType, heading: String) -> some View {
        let rows = unit.attackRows(type)
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading(text: heading)
                ForEach(rows) { row in
                    AttackRowView(row: row, showsCarriers: unit.hasMixedModels)
                }
            }
        }
    }

    @ViewBuilder
    private func otherWargear(_ unit: ArmyUnit) -> some View {
        let items = unit.otherWargear
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                SectionHeading(text: "Other wargear")
                Text(items.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }
}

// MARK: - Pieces

struct SectionHeading: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.bold))
            .foregroundStyle(Theme.quietText)
    }
}

struct Badge: View {
    let text: String
    let systemImage: String
    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.primaryText)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Theme.raised, in: Capsule())
    }
}

struct StatBox: View {
    let label: String
    let value: String
    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.quietText)
            Text(value)
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.primaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// One model: its name (when the unit mixes model types) and gear.
struct ModelChip: View {
    let member: ArmyModel
    let showsName: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                if showsName {
                    Text(member.name)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                Text(gear)
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(8)
            .foregroundStyle(Theme.primaryText)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                if !member.isAlive {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Theme.quietText, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
            .opacity(member.isAlive ? 1 : 0.35)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(member.name), \(gear), \(member.isAlive ? "alive" : "removed")")
    }

    /// Weapons other than the basic close combat weapon, then other gear.
    private var gear: String {
        let names = member.weapons.map(\.name).filter { $0.lowercased() != "close combat weapon" }
            + member.otherWargear
        return names.isEmpty ? member.weapons.map(\.name).joined(separator: ", ") : names.joined(separator: ", ")
    }
}
