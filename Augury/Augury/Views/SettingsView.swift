import SwiftUI
import AuguryKit

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingNewGame = false

    var body: some View {
        NavigationStack {
            List {
                Section("Game") {
                    Button("New game: bring every model back") {
                        confirmingNewGame = true
                    }
                    ForEach(ArmySide.allCases) { side in
                        if model.armies[side] != nil {
                            Button("Remove \(Theme.sideName(side).lowercased()) list", role: .destructive) {
                                model.clearArmy(side)
                            }
                        }
                    }
                }

                Section {
                    LabeledContent("Source", value: "Wahapedia")
                    LabeledContent("Status", value: statusText)
                    Button("Check for updates") {
                        Task { await model.refreshRules() }
                    }
                    .disabled(model.rulesStatus == .refreshing || model.rulesStatus == .loading)
                } header: {
                    Text("Rules data")
                } footer: {
                    Text("Rules data powered by Wahapedia. Augury is for personal use. After a rules update, re-import your lists to pick up new stats.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Bring every model back on both sides?", isPresented: $confirmingNewGame,
                                titleVisibility: .visible) {
                Button("New game") { model.newGame() }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var statusText: String {
        switch model.rulesStatus {
        case .loading: "Loading…"
        case .refreshing: "Checking…"
        case .ready(let version): "Up to date (\(version))"
        case .failed(_, let hasData): hasData ? "Offline, using saved data" : "Not downloaded yet"
        }
    }
}
