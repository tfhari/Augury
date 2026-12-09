import SwiftUI
import AuguryKit

/// Colors and sizes shared across screens. Same dark palette as Tome.
enum Theme {
    static let background = Color(hex: 0x0B0C0E)
    static let surface = Color(hex: 0x17191D)
    static let raised = Color(hex: 0x22252B)
    static let primaryText = Color(hex: 0xF2F3F5)
    static let secondaryText = Color(hex: 0xC9CED6)
    static let quietText = Color(hex: 0x8C929C)
    static let warning = Color(hex: 0xA27A30)

    static func sideColor(_ side: ArmySide) -> Color {
        switch side {
        case .mine: Color(hex: 0x3D63A8)
        case .opponent: Color(hex: 0x9A4A57)
        }
    }

    static func sideName(_ side: ArmySide) -> String {
        switch side {
        case .mine: "My army"
        case .opponent: "Opponent"
        }
    }

    /// Gap down the middle of the open Duo so nothing sits on the fold.
    static let creaseGap: CGFloat = 24
    static let cornerRadius: CGFloat = 16
    static let padding: CGFloat = 16
}

extension Color {
    /// A color from a hex value like `0x3D63A8`.
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
