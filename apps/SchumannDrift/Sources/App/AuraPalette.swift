import SwiftUI
import AuraDesign

public enum AuraPalette {
    public static let obsidian   = AuraTokens.ColorToken.surfaceCanvas
    public static let glass      = AuraTokens.ColorToken.surfaceElevated
    public static let borderline = AuraTokens.ColorToken.borderHairline
    public static let crimson    = AuraTokens.ColorToken.accentFocal
    public static let cyan       = AuraTokens.ColorToken.accentTelemetry
    public static let violet     = AuraTokens.ColorToken.accentFocalSubtle // verify signal mapping
    public static let emerald    = AuraTokens.ColorToken.statusPass
    public static let amber      = AuraTokens.ColorToken.statusWarn
}

public typealias Aura = AuraPalette
