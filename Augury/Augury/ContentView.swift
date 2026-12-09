import SwiftUI
import AuguryKit

/// Picks the layout from the screen:
///
/// - iPhone Duo open, or iPad: unit list on the left, the selected unit's
///   card on the right, with a gap over the fold.
/// - iPhone Duo closed (outer display) or any phone-shaped screen: one
///   list you tap into.
///
/// On the Duo the hinge decides. Elsewhere the screen's shape does, the same
/// way Tome does it.
struct ContentView: View {
    @Environment(AppModel.self) private var model

    @State private var hingeSaysFolded: Bool?
    @State private var shapeSaysFolded: Bool?

    private var isTwoPane: Bool {
        if let folded = hingeSaysFolded { return !folded }
        return shapeSaysFolded == false
    }

    var body: some View {
        Group {
            if isTwoPane {
                TwoPaneLayout()
            } else {
                CompactLayout()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Theme.background
                .ignoresSafeArea()
                .onGeometryChange(for: Bool.self) { proxy in
                    Self.looksFolded(proxy.size)
                } action: { folded in
                    shapeSaysFolded = folded
                }
        }
        .onHingeChange { _, context in
            guard let hinge = context.hinge else {
                hingeSaysFolded = nil
                return
            }
            let folded = hinge.status == .closed
            if hingeSaysFolded != folded {
                hingeSaysFolded = folded
            }
        }
        .task {
            await model.start()
        }
        .preferredColorScheme(.dark)
    }

    /// Phone-shaped (much taller than wide, or the reverse).
    static func looksFolded(_ size: CGSize) -> Bool {
        let long = max(size.width, size.height)
        let short = min(size.width, size.height)
        guard short > 0 else { return false }
        return long / short > 1.45
    }
}

/// Open Duo and iPad: list and card side by side.
struct TwoPaneLayout: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        GeometryReader { geo in
            let half = max(0, (geo.size.width - Theme.creaseGap) / 2)
            HStack(spacing: Theme.creaseGap) {
                ArmyPane(navigates: false)
                    .frame(width: half)
                Group {
                    if let unit = model.selectedUnit {
                        UnitCardView(unitID: unit.id, side: model.side)
                            .id(unit.id)
                    } else {
                        EmptyStateView()
                    }
                }
                .frame(width: half)
            }
        }
    }
}

/// Folded Duo or a regular phone: tap a unit to open its card.
struct CompactLayout: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ArmyPane(navigates: true)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: UUID.self) { unitID in
                    UnitCardView(unitID: unitID, side: model.side)
                }
        }
    }
}

#Preview("Open Duo") {
    ContentView()
        .frame(width: 760, height: 680)
        .environment(AppModel())
}

#Preview("Folded") {
    ContentView()
        .frame(width: 380, height: 820)
        .environment(AppModel())
}
