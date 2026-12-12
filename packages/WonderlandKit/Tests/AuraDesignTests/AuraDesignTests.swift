import XCTest
@testable import AuraDesign

final class AuraDesignTests: XCTestCase {
    func testFocalAccentAndSurfaceColorsAreConstructed() {
        let theme = AuraTheme.default
        XCTAssertNotNil(theme.canvas)
        XCTAssertNotNil(theme.elevated)
        XCTAssertNotNil(theme.focalAccent)
        XCTAssertEqual(AuraTokens.SpacingToken.lg, 16)
        XCTAssertEqual(AuraTokens.RadiusToken.md, 8)
    }
}
