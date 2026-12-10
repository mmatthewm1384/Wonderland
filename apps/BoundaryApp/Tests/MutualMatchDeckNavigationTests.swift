import Foundation
import XCTest
@testable import BoundaryApp

@MainActor
final class MutualMatchDeckNavigationTests: XCTestCase {
    private func makeSampleItems(count: Int) -> [BoundaryDeckItem] {
        (0..<count).map { index in
            BoundaryDeckItem(id: "item_\(index)", title: "Card \(index)")
        }
    }

    func testAdvanceCardOnEmptyDeckLeavesIndexZeroAndFiresActivityHook() {
        let viewModel = MutualMatchDeckViewModel()
        viewModel.visibleItems = []
        viewModel.currentIndex = 0

        var activityCount = 0
        viewModel.advanceCard {
            activityCount += 1
        }

        XCTAssertEqual(viewModel.currentIndex, 0)
        XCTAssertEqual(activityCount, 1)
    }

    func testStepBackCardOnEmptyDeckLeavesIndexZeroAndFiresActivityHook() {
        let viewModel = MutualMatchDeckViewModel()
        viewModel.visibleItems = []
        viewModel.currentIndex = 0

        var activityCount = 0
        viewModel.stepBackCard {
            activityCount += 1
        }

        XCTAssertEqual(viewModel.currentIndex, 0)
        XCTAssertEqual(activityCount, 1)
    }

    func testAdvanceCardClampsAtUpperBound() {
        let viewModel = MutualMatchDeckViewModel()
        viewModel.visibleItems = makeSampleItems(count: 3)
        viewModel.currentIndex = 0

        var activityCount = 0
        let hook: @MainActor () -> Void = { activityCount += 1 }

        viewModel.advanceCard(onUserActivity: hook)
        XCTAssertEqual(viewModel.currentIndex, 1)

        viewModel.advanceCard(onUserActivity: hook)
        XCTAssertEqual(viewModel.currentIndex, 2)

        // Repeated calls at the final index must clamp to visibleItems.count - 1.
        viewModel.advanceCard(onUserActivity: hook)
        XCTAssertEqual(viewModel.currentIndex, 2)
        XCTAssertEqual(activityCount, 3)
    }

    func testStepBackCardClampsAtLowerBoundZero() {
        let viewModel = MutualMatchDeckViewModel()
        viewModel.visibleItems = makeSampleItems(count: 3)
        viewModel.currentIndex = 2

        var activityCount = 0
        let hook: @MainActor () -> Void = { activityCount += 1 }

        viewModel.stepBackCard(onUserActivity: hook)
        XCTAssertEqual(viewModel.currentIndex, 1)

        viewModel.stepBackCard(onUserActivity: hook)
        XCTAssertEqual(viewModel.currentIndex, 0)

        // Repeated calls at index 0 must stay clamped at 0.
        viewModel.stepBackCard(onUserActivity: hook)
        XCTAssertEqual(viewModel.currentIndex, 0)
        XCTAssertEqual(activityCount, 3)
    }

    func testSingleItemDeckStaysClampedAtIndexZero() {
        let viewModel = MutualMatchDeckViewModel()
        viewModel.visibleItems = makeSampleItems(count: 1)
        viewModel.currentIndex = 0

        viewModel.stepBackCard(onUserActivity: nil)
        XCTAssertEqual(viewModel.currentIndex, 0)

        viewModel.advanceCard(onUserActivity: nil)
        XCTAssertEqual(viewModel.currentIndex, 0)

        viewModel.stepBackCard(onUserActivity: nil)
        XCTAssertEqual(viewModel.currentIndex, 0)
    }
}
