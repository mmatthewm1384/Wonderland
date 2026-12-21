import SwiftUI
import AuraDesign

public enum AuraPalette {
    public static var obsidian: Color   { AuraTokens.ColorToken.surfaceCanvas }
    public static var glass: Color      { AuraTokens.ColorToken.surfaceElevated }
    public static var borderline: Color { AuraTokens.ColorToken.borderHairline }
    public static var crimson: Color    { AuraTokens.ColorToken.accentFocal }
    public static var cyan: Color       { AuraTokens.ColorToken.accentTelemetry }
    public static var violet: Color     { AuraTokens.ColorToken.accentViolet }
    public static var emerald: Color    { AuraTokens.ColorToken.statusPass }
    public static var amber: Color      { AuraTokens.ColorToken.statusWarn }
}

public typealias Aura = AuraPalette
