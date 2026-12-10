import Foundation
import SwiftUI

// MARK: - Idle Inactivity Timer Extension for BoundaryAppCoordinator

extension BoundaryAppCoordinator {
    /// Starts or resets the idle inactivity timer so the standby cover engages automatically
    /// after `idleTimeoutSeconds` elapses while the vault is unlocked.
    /// Pass `nil` or a non-positive value to disable automatic idle locking.
    func configureIdleLockTimer(idleTimeoutSeconds: TimeInterval?) {
        cancelIdleLockTimer()
        guard let timeout = idleTimeoutSeconds, timeout > 0 else {
            return
        }
        guard !deckViewModel.isLocked else {
            return
        }

        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, !self.deckViewModel.isLocked else { return }
                self.lockImmediatelyToStandby(reason: "Locked automatically after inactivity.")
            }
        }

        setIdleTimerWorkItem(workItem)
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: workItem)
    }

    /// Call whenever the user interacts with the deck or pairing view so active use
    /// resets the inactivity countdown while the vault remains unlocked.
    func recordUserActivity(idleTimeoutSeconds: TimeInterval?) {
        guard !deckViewModel.isLocked else { return }
        configureIdleLockTimer(idleTimeoutSeconds: idleTimeoutSeconds)
    }

    /// Cancels any scheduled idle inactivity lock without altering current lock state.
    func cancelIdleLockTimer() {
        cancelCurrentIdleTimerWorkItem()
    }

    /// Cancels any pending timer and removes this coordinator's timer box from the registry.
    /// Call from `stopAll()` and/or coordinator deallocation cleanup.
    func releaseIdleLockTimerResources() {
        removeIdleTimerBoxForSelf()
    }
}

// MARK: - Stored Timer Reference Helper (Drop-In Backing for Coordinator)

/// Thread-safe holder for the pending idle lock `DispatchWorkItem` so `BoundaryAppCoordinator`
/// can reschedule or cancel it cleanly across main-actor and teardown paths.
final class IdleLockTimerBox: @unchecked Sendable {
    private let lock = NSLock()
    private var workItem: DispatchWorkItem?

    func replace(with nextItem: DispatchWorkItem?) {
        lock.lock()
        let previous = workItem
        workItem = nextItem
        lock.unlock()
        previous?.cancel()
    }

    func cancelAndClear() {
        lock.lock()
        let existing = workItem
        workItem = nil
        lock.unlock()
        existing?.cancel()
    }
}

private extension BoundaryAppCoordinator {
    private static var idleTimerBoxes: [ObjectIdentifier: IdleLockTimerBox] = [:]
    private static let idleTimerMapLock = NSLock()

    private func boxForSelf() -> IdleLockTimerBox {
        let key = ObjectIdentifier(self)
        Self.idleTimerMapLock.lock()
        defer { Self.idleTimerMapLock.unlock() }
        if let existing = Self.idleTimerBoxes[key] {
            return existing
        }
        let created = IdleLockTimerBox()
        Self.idleTimerBoxes[key] = created
        return created
    }

    private func setIdleTimerWorkItem(_ item: DispatchWorkItem?) {
        boxForSelf().replace(with: item)
    }

    private func cancelCurrentIdleTimerWorkItem() {
        let key = ObjectIdentifier(self)
        Self.idleTimerMapLock.lock()
        let existingBox = Self.idleTimerBoxes[key]
        Self.idleTimerMapLock.unlock()
        existingBox?.cancelAndClear()
    }

    private func removeIdleTimerBoxForSelf() {
        let key = ObjectIdentifier(self)
        Self.idleTimerMapLock.lock()
        let existingBox = Self.idleTimerBoxes.removeValue(forKey: key)
        Self.idleTimerMapLock.unlock()
        existingBox?.cancelAndClear()
    }
}
