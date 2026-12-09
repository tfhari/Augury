import Foundation
import Observation
import AuguryKit

/// Everything the screens share: both armies, which one is showing, the
/// selected unit, casualties (with undo), and the rules data.
@Observable
final class AppModel {

    enum RulesStatus: Equatable {
        case loading
        case refreshing
        case ready(version: String)
        case failed(message: String, hasData: Bool)
    }

    /// One removed model, so undo can bring it back.
    struct Casualty: Equatable {
        let side: ArmySide
        let unitID: UUID
        let modelID: UUID
    }

    var armies: [ArmySide: Army] = [:]
    var side: ArmySide = .mine
    var selectedUnitID: UUID?
    private(set) var rulesStatus: RulesStatus = .loading
    private(set) var dataset: RulesDataset?
    private(set) var history: [Casualty] = []

    private let library: RulesLibrary
    private let armyStore: ArmyStore?

    init() {
        let cache = (try? RulesCache.standard())
            ?? RulesCache(directory: FileManager.default.temporaryDirectory.appendingPathComponent("Augury"))
        library = RulesLibrary(provider: WahapediaProvider(), cache: cache)
        armyStore = try? ArmyStore.standard()
        for side in ArmySide.allCases {
            armies[side] = armyStore?.load(side)
        }
        selectedUnitID = armies[.mine]?.units.first?.id
    }

    var currentArmy: Army? { armies[side] }

    var selectedUnit: ArmyUnit? {
        guard let id = selectedUnitID else { return nil }
        return currentArmy?.units.first { $0.id == id }
    }

    func unit(_ id: UUID, side: ArmySide) -> ArmyUnit? {
        armies[side]?.units.first { $0.id == id }
    }

    // MARK: - Rules data

    /// Loads saved rules data, then checks for an update.
    func start() async {
        dataset = await library.loadCached()
        if let version = dataset?.sourceVersion {
            rulesStatus = .ready(version: version)
        }
        await refreshRules()
    }

    func refreshRules() async {
        rulesStatus = .refreshing
        let result = await library.refresh()
        dataset = await library.dataset
        switch result {
        case .upToDate(let version), .updated(_, let version):
            rulesStatus = .ready(version: version)
        case .failed(let message, let usingCache):
            rulesStatus = .failed(message: message, hasData: usingCache)
        }
    }

    // MARK: - Armies

    /// Imports a pasted list for one side, replacing what was there.
    @discardableResult
    func importList(_ text: String, as side: ArmySide) throws -> Army {
        let roster = try RosterImport.parse(text)
        let army = ArmyBuilder.build(roster, rules: dataset)
        armies[side] = army
        history.removeAll { $0.side == side }
        save(side)
        self.side = side
        selectedUnitID = army.units.first?.id
        return army
    }

    func clearArmy(_ side: ArmySide) {
        armies[side] = nil
        history.removeAll { $0.side == side }
        save(side)
        if self.side == side { selectedUnitID = nil }
    }

    /// Every model back on the table, on both sides.
    func newGame() {
        for side in ArmySide.allCases {
            armies[side]?.restoreAll()
            save(side)
        }
        history.removeAll()
    }

    func showSide(_ side: ArmySide) {
        guard self.side != side else { return }
        self.side = side
        selectedUnitID = armies[side]?.units.first?.id
    }

    // MARK: - Casualties

    /// Removes a living model, or brings a removed one back.
    func toggleModel(_ modelID: UUID, inUnit unitID: UUID, side: ArmySide) {
        guard let model = unit(unitID, side: side)?.models.first(where: { $0.id == modelID }) else { return }
        armies[side]?.setModel(modelID, inUnit: unitID, alive: !model.isAlive)
        if model.isAlive {
            history.append(Casualty(side: side, unitID: unitID, modelID: modelID))
        } else {
            history.removeAll { $0.modelID == modelID }
        }
        save(side)
    }

    /// Removes the unit's most ordinary model.
    func removeOne(fromUnit unitID: UUID, side: ArmySide) {
        guard let casualty = unit(unitID, side: side)?.defaultCasualty else { return }
        toggleModel(casualty.id, inUnit: unitID, side: side)
    }

    var canUndo: Bool { !history.isEmpty }

    /// Brings back the last model removed, on either side.
    func undo() {
        guard let last = history.popLast() else { return }
        armies[last.side]?.setModel(last.modelID, inUnit: last.unitID, alive: true)
        save(last.side)
    }

    private func save(_ side: ArmySide) {
        try? armyStore?.save(armies[side], as: side)
    }
}
