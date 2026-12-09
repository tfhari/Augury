import SwiftUI
import AuguryKit

/// The left pane (or the whole screen when folded): which army is showing,
/// its units, and the import, settings and undo buttons.
struct ArmyPane: View {
    @Environment(AppModel.self) private var model
    /// Folded layout: rows push the unit card. Open layout: rows select it.
    let navigates: Bool

    @State private var showingImport = false
    @State private var showingSettings = false
    @State private var showingWarnings = false

    var body: some View {
        VStack(spacing: 0) {
            header
            if let army = model.currentArmy {
                unitList(army)
            } else {
                noArmy
            }
        }
        .background(Theme.background)
        .sheet(isPresented: $showingImport) {
            ImportView(initialSide: model.side)
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Picker("Army", selection: Binding(get: { model.side }, set: { model.showSide($0) })) {
                    ForEach(ArmySide.allCases) { side in
                        Text(Theme.sideName(side)).tag(side)
                    }
                }
                .pickerStyle(.segmented)

                Button {
                    model.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(!model.canUndo)
                .accessibilityLabel("Undo last casualty")

                Button {
                    showingImport = true
                } label: {
                    Image(systemName: "square.and.arrow.down")
                }
                .accessibilityLabel("Import list")

                Button {
                    showingSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Settings")
            }
            .font(.title3)
            .tint(Theme.primaryText)

            if let army = model.currentArmy {
                VStack(alignment: .leading, spacing: 2) {
                    Text(army.name)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(Theme.primaryText)
                    Text(subtitle(army))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
                if !army.warnings.isEmpty {
                    warningBanner(army.warnings)
                }
            }
        }
        .padding(Theme.padding)
    }

    private func subtitle(_ army: Army) -> String {
        [army.faction, army.detachment, army.totalPoints.map { "\($0) pts" }]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func warningBanner(_ warnings: [String]) -> some View {
        Button {
            showingWarnings.toggle()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Label(warnings.count == 1 ? "1 import problem" : "\(warnings.count) import problems",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.semibold))
                if showingWarnings {
                    ForEach(warnings, id: \.self) { warning in
                        Text(warning)
                            .font(.footnote)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
            .foregroundStyle(Theme.primaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Theme.warning.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Units

    private func unitList(_ army: Army) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(sections(army), id: \.title) { section in
                    Text(section.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.quietText)
                        .padding(.top, 8)
                    ForEach(section.units) { unit in
                        row(unit)
                    }
                }
            }
            .padding(.horizontal, Theme.padding)
            .padding(.bottom, Theme.padding)
        }
    }

    private struct UnitSection {
        let title: String
        let units: [ArmyUnit]
    }

    /// Units grouped under their list headings, in list order.
    private func sections(_ army: Army) -> [UnitSection] {
        var titles: [String] = []
        var grouped: [String: [ArmyUnit]] = [:]
        for unit in army.units {
            let title = unit.role ?? "UNITS"
            if grouped[title] == nil { titles.append(title) }
            grouped[title, default: []].append(unit)
        }
        return titles.map { UnitSection(title: $0, units: grouped[$0] ?? []) }
    }

    @ViewBuilder
    private func row(_ unit: ArmyUnit) -> some View {
        if navigates {
            NavigationLink(value: unit.id) {
                UnitRow(unit: unit, isSelected: false, side: model.side)
            }
            .buttonStyle(.plain)
        } else {
            Button {
                model.selectedUnitID = unit.id
            } label: {
                UnitRow(unit: unit, isSelected: model.selectedUnitID == unit.id, side: model.side)
            }
            .buttonStyle(.plain)
        }
    }

    private var noArmy: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("No list for \(Theme.sideName(model.side).lowercased()) yet")
                .font(.headline)
                .foregroundStyle(Theme.primaryText)
            Button("Import a list") {
                showingImport = true
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.sideColor(model.side))
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

struct UnitRow: View {
    let unit: ArmyUnit
    let isSelected: Bool
    let side: ArmySide

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if unit.isWarlord {
                        Image(systemName: "crown.fill")
                            .font(.caption)
                            .foregroundStyle(Theme.warning)
                    }
                    Text(unit.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.primaryText)
                        .strikethrough(unit.isDestroyed)
                }
                Text(modelsText)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            if let points = unit.points {
                Text("\(points)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.quietText)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isSelected ? Theme.sideColor(side).opacity(0.35) : Theme.surface)
        )
        .opacity(unit.isDestroyed ? 0.5 : 1)
        .contentShape(Rectangle())
    }

    private var modelsText: String {
        if unit.isDestroyed { return "Destroyed" }
        let alive = unit.aliveModels.count
        let total = unit.models.count
        if total == 1 { return "1 model" }
        return alive == total ? "\(total) models" : "\(alive) of \(total) models"
    }
}

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "scope")
                .font(.largeTitle)
            Text("Pick a unit")
                .font(.headline)
        }
        .foregroundStyle(Theme.quietText)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
