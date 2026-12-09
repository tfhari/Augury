import SwiftUI
import UIKit
import AuguryKit

/// Paste a list from the official app or New Recruit and pick whose it is.
struct ImportView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var side: ArmySide
    @State private var text = ""
    @State private var errorMessage: String?

    init(initialSide: ArmySide) {
        _side = State(initialValue: initialSide)
    }

    private var detected: RosterFormat? {
        RosterImport.detectFormat(text)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Picker("Whose list", selection: $side) {
                    ForEach(ArmySide.allCases) { side in
                        Text(Theme.sideName(side)).tag(side)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text(formatText)
                        .font(.footnote)
                        .foregroundStyle(detected == nil ? Theme.quietText : Theme.secondaryText)
                    Spacer()
                    Button("Paste") {
                        if let pasted = UIPasteboard.general.string {
                            text = pasted
                        }
                    }
                }

                TextEditor(text: $text)
                    .font(.footnote.monospaced())
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(Theme.warning)
                }
                if model.dataset == nil {
                    Text("Rules data hasn't downloaded yet, so weapon stats will be missing. You can import now and re-import once it's ready.")
                        .font(.footnote)
                        .foregroundStyle(Theme.warning)
                }
            }
            .padding(Theme.padding)
            .background(Theme.background)
            .navigationTitle("Import list")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import") { importList() }
                        .disabled(detected == nil)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var formatText: String {
        switch detected {
        case .gwApp: "Official Warhammer 40,000 app export"
        case .newRecruitText: "New Recruit export"
        case nil: text.isEmpty ? "Paste an exported list" : "Not a list format Augury knows"
        }
    }

    private func importList() {
        do {
            try model.importList(text, as: side)
            dismiss()
        } catch RosterImportError.noUnitsFound {
            errorMessage = "Couldn't find any units in that list."
        } catch {
            errorMessage = "Couldn't read that list."
        }
    }
}
