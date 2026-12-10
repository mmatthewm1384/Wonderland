import CryptoKit
import Foundation
import XCTest
@testable import BoundaryApp

private final class StubBiometricUnlocker: BiometricUnlocking, @unchecked Sendable {
    private let outcome: Result<Bool, Error>

    init(outcome: Result<Bool, Error>) {
        self.outcome = outcome
    }

    func authenticateUser(reason: String, allowPasscodeFallback: Bool) async throws -> Bool {
        _ = (reason, allowPasscodeFallback)
        return try outcome.get()
    }
}

@MainActor
final class BoundaryAppCoordinatorIdleLockTests: XCTestCase {
    nonisolated(unsafe) private var tempDir: URL!
    nonisolated(unsafe) private var keychainBackend: InMemoryKeychainBackend!
    nonisolated(unsafe) private var keychainManager: BoundaryKeychainManager!
    nonisolated(unsafe) private var dbURL: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wl_idle_lock_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let backend = InMemoryKeychainBackend()
        let manager = BoundaryKeychainManager(backend: backend)

        tempDir = dir
        keychainBackend = backend
        keychainManager = manager
        dbURL = dir.appendingPathComponent("idle_lock.sqlite")
    }

    override func tearDownWithError() throws {
        keychainManager = nil
        keychainBackend = nil
        if let dir = tempDir {
            try? FileManager.default.removeItem(at: dir)
            tempDir = nil
        }
        try super.tearDownWithError()
    }

    private func makeUnlockedCoordinator(keyAccount: String, pairID: String) async throws -> BoundaryAppCoordinator {
        let catalogVersion = 2
        let t0 = Date(timeIntervalSince1970: 1_765_600_000)

        let catalogItems = [
            CatalogPromptMetadata(
                itemID: "sensory.blindfold",
                title: "Blindfold Play",
                domain: "Sensory",
                version: catalogVersion
            ),
            CatalogPromptMetadata(
                itemID: "pace.slow_build",
                title: "Slow Build Pacing",
                domain: "Pace",
                version: catalogVersion
            ),
        ]

        let seedStore = try SQLCipherBoundaryStore(
            databaseURL: dbURL,
            keychain: keychainManager,
            keyAccount: keyAccount
        )
        try seedStore.upsertLocalRating(
            StoredLocalRating(
                itemID: "sensory.blindfold",
                catalogVersion: catalogVersion,
                stance: .yesReady,
                privateConditionNote: nil,
                updatedAt: t0
            )
        )
        try seedStore.upsertLocalRating(
            StoredLocalRating(
                itemID: "pace.slow_build",
                catalogVersion: catalogVersion,
                stance: .curiousDiscuss,
                privateConditionNote: nil,
                updatedAt: t0
            )
        )
        _ = try seedStore.reconcileMutualMatches(
            pairID: pairID,
            catalogVersion: catalogVersion,
            confirmedMutualItemIDs: ["sensory.blindfold", "pace.slow_build"],
            timestamp: t0
        )
        seedStore.close()

        let coordinator = try BoundaryAppCoordinator(
            displayName: "Local-iPhone",
            databaseURL: dbURL,
            keychain: keychainManager,
            keyAccount: keyAccount,
            catalogVersion: catalogVersion,
            catalogItems: catalogItems,
            biometricUnlocker: StubBiometricUnlocker(outcome: .success(true))
        )

        let remoteAgree = P256.KeyAgreement.PrivateKey()
        let remoteSign = P256.Signing.PrivateKey()
        let localAgree = P256.KeyAgreement.PrivateKey()
        let secret = try localAgree.sharedSecretFromKeyAgreement(with: remoteAgree.publicKey)
        let record = PairingRecord(
            pairID: pairID,
            peerSigningPublicKeyRaw: remoteSign.publicKey.rawRepresentation,
            peerAgreementPublicKeyRaw: remoteAgree.publicKey.rawRepresentation,
            negotiatedCatalogVersion: 2,
            createdAt: t0,
            lastSyncedAt: nil,
            lastInboundCounter: 0,
            lastOutboundCounter: 0
        )
        await coordinator.handlePairingCompleted(record, sharedSecret: secret)
        await coordinator.unlockVaultWithBiometrics()
        XCTAssertFalse(coordinator.deckViewModel.isLocked)
        return coordinator
    }

    func testIdleTimerLocksAutomaticallyAfterTimeout() async throws {
        let coordinator = try await makeUnlockedCoordinator(
            keyAccount: "vault_key_idle_expire",
            pairID: "pair_idle_expire"
        )
        defer {
            coordinator.cancelIdleLockTimer()
            coordinator.stopAll()
        }

        coordinator.configureIdleLockTimer(idleTimeoutSeconds: 0.15)
        XCTAssertFalse(coordinator.deckViewModel.isLocked)

        try await Task.sleep(nanoseconds: 250_000_000)

        XCTAssertTrue(coordinator.deckViewModel.isLocked)
        XCTAssertTrue(coordinator.deckViewModel.allItems.isEmpty)
        XCTAssertEqual(coordinator.syncStatusMessage, "Locked automatically after inactivity.")
    }

    func testDeckActivityResetsIdleCountdownBeforeExpiration() async throws {
        let coordinator = try await makeUnlockedCoordinator(
            keyAccount: "vault_key_idle_reset",
            pairID: "pair_idle_reset"
        )
        defer {
            coordinator.cancelIdleLockTimer()
            coordinator.stopAll()
        }

        let timeout: TimeInterval = 0.25
        coordinator.configureIdleLockTimer(idleTimeoutSeconds: timeout)

        try await Task.sleep(nanoseconds: 140_000_000)
        coordinator.navigateNextDeckCard(idleTimeoutSeconds: timeout)

        try await Task.sleep(nanoseconds: 140_000_000)
        XCTAssertFalse(coordinator.deckViewModel.isLocked)

        try await Task.sleep(nanoseconds: 160_000_000)
        XCTAssertTrue(coordinator.deckViewModel.isLocked)
    }
}
