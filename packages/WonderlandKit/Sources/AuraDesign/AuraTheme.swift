import SwiftUI

public struct AuraTheme: Sendable {
    public let canvas: Color
    public let elevated: Color
    public let overlay: Color
    public let borderHairline: Color
    public let borderFocus: Color
    public let textPrimary: Color
    public let textSecondary: Color
    public let focalAccent: Color
    public let telemetryAccent: Color

    public init(
        canvas: Color = AuraTokens.ColorToken.surfaceCanvas,
        elevated: Color = AuraTokens.ColorToken.surfaceElevated,
        overlay: Color = AuraTokens.ColorToken.surfaceOverlay,
        borderHairline: Color = AuraTokens.ColorToken.borderHairline,
        borderFocus: Color = AuraTokens.ColorToken.borderFocus,
        textPrimary: Color = AuraTokens.ColorToken.textPrimary,
        textSecondary: Color = AuraTokens.ColorToken.textSecondary,
        focalAccent: Color = AuraTokens.ColorToken.accentFocal,
        telemetryAccent: Color = AuraTokens.ColorToken.accentTelemetry
    ) {
        self.canvas = canvas
        self.elevated = elevated
        self.overlay = overlay
        self.borderHairline = borderHairline
        self.borderFocus = borderFocus
        self.textPrimary = textPrimary
        self.textSecondary = textSecondary
        self.focalAccent = focalAccent
        self.telemetryAccent = telemetryAccent
    }

    public static let `default` = AuraTheme()
}

public struct AuraCardModifier: ViewModifier {
    public let theme: AuraTheme

    public init(theme: AuraTheme = .default) {
        self.theme = theme
    }

    public func body(content: Content) -> some View {
        content
            .padding(AuraTokens.SpacingToken.lg)
            .background(theme.elevated)
            .clipShape(RoundedRectangle(cornerRadius: AuraTokens.RadiusToken.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AuraTokens.RadiusToken.md, style: .continuous)
                    .stroke(theme.borderHairline, lineWidth: 1)
            )
    }
}

public extension View {
    func auraSurfaceCard(theme: AuraTheme = .default) -> some View {
        modifier(AuraCardModifier(theme: theme))
    }
}
