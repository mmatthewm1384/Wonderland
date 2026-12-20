import SwiftUI
import AuraDesign

enum AuraTheme {
    static let obsidian = AuraTokens.ColorToken.surfaceCanvas
    static let surface  = AuraTokens.ColorToken.surfaceElevated
    static let border   = AuraTokens.ColorToken.borderHairline
    static let crimson  = AuraTokens.ColorToken.accentFocal
    static let cyan     = AuraTokens.ColorToken.accentTelemetry
    static let green    = AuraTokens.ColorToken.statusPass
    static let violet   = AuraTokens.ColorToken.accentFocalSubtle // verify signal mapping
}

typealias AuraPalette = AuraTheme
