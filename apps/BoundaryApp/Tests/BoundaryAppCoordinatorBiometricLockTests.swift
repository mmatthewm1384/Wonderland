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
final class BoundaryAppCoordinatorBiometricLockTests: XCTestCase {
    private nonisolated(unsafe) var tempDir: URL!
    private nonisolated(unsafe) var keychainBackend: InMemoryKeychainBackend!
    private nonisolated(unsafe) var keychainManager: BoundaryKeychainManager!
    private nonisolated(unsafe) var dbURL: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("wl_biometric_lock_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let backend = InMemoryKeychainBackend()
        let manager = BoundaryKeychainManager(backend: backend)

        tempDir = dir
        keychainBackend = backend
        keychainManager = manager
        dbURL = dir.appendingPathComponent("biometric_lock.sqlite")
    }

    override func tearDownWithError() throws {
        keychainManager = nil
        keychainBackend = nil
        if let dir = tempDir {
            try? FileManager.default.removeItem(at: dir)
        }
        tempDir = nil
        dbURL = nil
        try super.tearDownWithError()
    }

    private func makeSeededCoordinator(
        keyAccount: String,
        pairID: String,
        biometricUnlocker: BiometricUnlocking?
    ) throws -> BoundaryAppCoordinator {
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

        return try BoundaryAppCoordinator(
            displayName: "Local-iPhone",
            databaseURL: dbURL,
            keychain: keychainManager,
            keyAccount: keyAccount,
            catalogVersion: catalogVersion,
            catalogItems: catalogItems,
            biometricUnlocker: biometricUnlocker
        )
    }

    private func attachPairing(to coordinator: BoundaryAppCoordinator, pairID: String) async throws {
        let remoteAgree = P256.KeyAgreement.PrivateKey()
        let remoteSign = P256.Signing.PrivateKey()
        let localAgree = P256.KeyAgreement.PrivateKey()
        let secret = try localAgree.sharedSecretFromKeyAgreement(with: remoteAgree.publicKey)
        let record = PairingRecord(
            pairID: pairID,
            peerSigningPublicKeyRaw: remoteSign.publicKey.rawRepresentation,
            peerAgreementPublicKeyRaw: remoteAgree.publicKey.rawRepresentation,
            negotiatedCatalogVersion: 2,
            createdAt: Date(timeIntervalSince1970: 1_765_600_000),
            lastSyncedAt: nil,
            lastInboundCounter: 0,
            lastOutboundCounter: 0
        )
        await coordinator.handlePairingCompleted(record, sharedSecret: secret)
    }

    func testLockImmediatelyIsSynchronousAndUnlockLoadsMatchesOnSuccess() async throws {
        let pairID = "pair_bio_success"
        let coordinator = try makeSeededCoordinator(
            keyAccount: "vault_key_bio_ok",
            pairID: pairID,
            biometricUnlocker: StubBiometricUnlocker(outcome: .success(true))
        )
        defer { coordinator.stopAll() }

        try await attachPairing(to: coordinator, pairID: pairID)

        XCTAssertTrue(coordinator.deckViewModel.isLocked)
        XCTAssertTrue(coordinator.deckViewModel.allItems.isEmpty)

        await coordinator.unlockVaultWithBiometrics()
        XCTAssertFalse(coordinator.deckViewModel.isLocked)
        XCTAssertEqual(
            coordinator.deckViewModel.allItems.map(\.id).sorted(),
            ["pace.slow_build", "sensory.blindfold"]
        )

        coordinator.lockImmediatelyToStandby(reason: "Standby engaged")
        XCTAssertTrue(coordinator.deckViewModel.isLocked)
        XCTAssertTrue(coordinator.deckViewModel.allItems.isEmpty)
        XCTAssertEqual(coordinator.syncStatusMessage, "Standby engaged")
    }

    func testUnlockVaultWithBiometricsStaysLockedOnFailure() async throws {
        let pairID = "pair_bio_fail"
        let coordinator = try makeSeededCoordinator(
            keyAccount: "vault_key_bio_fail",
            pairID: pairID,
            biometricUnlocker: StubBiometricUnlocker(outcome: .failure(BiometricLockError.authenticationFailed))
        )
        defer { coordinator.stopAll() }

        try await attachPairing(to: coordinator, pairID: pairID)
        XCTAssertTrue(coordinator.deckViewModel.isLocked)

        await coordinator.unlockVaultWithBiometrics()
        XCTAssertTrue(coordinator.deckViewModel.isLocked)
        XCTAssertTrue(coordinator.deckViewModel.allItems.isEmpty)
        XCTAssertEqual(
            coordinator.syncErrorMessage,
            "Biometric authentication failed; standby cover active."
        )
    }
}
