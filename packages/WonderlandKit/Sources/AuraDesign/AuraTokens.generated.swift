// Generated from tokens.json (AURA v1.0.0). Regenerate via packages/aura-tokens/build_tokens.py.
import SwiftUI

public enum AuraTokens {
    public enum ColorToken {
        public static let surfaceCanvas = Color(red: 0.0314, green: 0.0353, blue: 0.0471) // #08090C
        public static let surfaceElevated = Color(red: 0.0627, green: 0.0706, blue: 0.0941) // #101218
        public static let surfaceOverlay = Color(red: 0.0863, green: 0.0980, blue: 0.1333) // #161922
        public static let surfaceSubtle = Color(red: 0.1098, green: 0.1255, blue: 0.1725) // #1C202C

        public static let textPrimary = Color(red: 0.9490, green: 0.9569, blue: 0.9725) // #F2F4F8
        public static let textSecondary = Color(red: 0.6549, green: 0.6902, blue: 0.7529) // #A7B0C0
        public static let textMuted = Color(red: 0.4314, green: 0.4667, blue: 0.5294) // #6E7787
        public static let textInverse = Color(red: 0.0314, green: 0.0353, blue: 0.0471) // #08090C

        public static let borderHairline = Color(red: 0.1373, green: 0.1569, blue: 0.2118) // #232836
        public static let borderStrong = Color(red: 0.2039, green: 0.2314, blue: 0.3059) // #343B4E
        public static let borderFocus = Color(red: 0.6902, green: 0.0000, blue: 0.2510) // #B00040

        public static let accentFocal = Color(red: 0.6902, green: 0.0000, blue: 0.2510) // #B00040
        public static let accentFocalHover = Color(red: 0.8000, green: 0.0000, blue: 0.2941) // #CC004B
        public static let accentFocalSubtle = Color(red: 0.2275, green: 0.0314, blue: 0.0980) // #3A0819
        public static let accentTelemetry = Color(red: 0.2196, green: 0.7412, blue: 0.9725) // #38BDF8

        public static let statusPass = Color(red: 0.1333, green: 0.7725, blue: 0.3686) // #22C55E
        public static let statusWarn = Color(red: 0.9608, green: 0.6196, blue: 0.0431) // #F59E0B
        public static let statusFail = Color(red: 0.9373, green: 0.2667, blue: 0.2667) // #EF4444
        public static let statusInfo = Color(red: 0.3765, green: 0.6471, blue: 0.9804) // #60A5FA
    }

    public enum SpacingToken {
        public static let xs: CGFloat = 4
        public static let sm: CGFloat = 8
        public static let md: CGFloat = 12
        public static let lg: CGFloat = 16
        public static let xl: CGFloat = 24
        public static let xxl: CGFloat = 32
    }

    public enum RadiusToken {
        public static let none: CGFloat = 0
        public static let sm: CGFloat = 4
        public static let md: CGFloat = 8
        public static let lg: CGFloat = 12
        public static let pill: CGFloat = 9999
    }
}
