import Foundation

enum DiscussionPaceStatus: String, Sendable {
    case unreviewed
    case curiousDiscuss
    case yesReady
}

struct BoundaryDeckItem: Identifiable, Sendable {
    let id: String
    let title: String
}

@MainActor
final class MutualMatchDeckViewModel {
    var isLocked: Bool = true
    var allItems: [BoundaryDeckItem] = []
    var visibleItems: [BoundaryDeckItem] = []
    var currentIndex: Int = 0

    func updatePaceStatus(
        for itemID: String,
        status: DiscussionPaceStatus,
        sessionNote: String
    ) async {
        _ = (itemID, status, sessionNote)
    }
}

@MainActor
final class BoundaryAppCoordinator {
    let deckViewModel = MutualMatchDeckViewModel()
    var syncStatusMessage: String?
    var syncErrorMessage: String?

    func lockImmediatelyToStandby(reason: String) {
        cancelIdleLockTimer()
        deckViewModel.isLocked = true
        deckViewModel.allItems = []
        deckViewModel.visibleItems = []
        deckViewModel.currentIndex = 0
        syncStatusMessage = reason
    }
}
