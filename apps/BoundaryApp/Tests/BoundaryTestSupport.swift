import CryptoKit
import Foundation
import os
@testable import BoundaryApp

protocol BiometricUnlocking: Sendable {
    func authenticateUser(reason: String, allowPasscodeFallback: Bool) async throws -> Bool
}

enum BiometricLockError: Error, Equatable, Sendable {
    case authenticationFailed
}

struct CatalogPromptMetadata: Equatable, Sendable {
    let itemID: String
    let title: String
    let domain: String
    let version: Int
}

enum RatingStance: String, Codable, Equatable, Sendable {
    case yesReady
    case curiousDiscuss
    case noHardLimit
}

struct StoredLocalRating: Codable, Equatable, Sendable {
    let itemID: String
    let catalogVersion: Int
    let stance: RatingStance
    let privateConditionNote: String?
    let updatedAt: Date
}

struct PairingRecord: Equatable, Sendable {
    let pairID: String
    let peerSigningPublicKeyRaw: Data
    let peerAgreementPublicKeyRaw: Data
    let negotiatedCatalogVersion: Int
    let createdAt: Date
    let lastSyncedAt: Date?
    let lastInboundCounter: UInt64
    let lastOutboundCounter: UInt64
}

final class InMemoryKeychainBackend: @unchecked Sendable {
    private let values = OSAllocatedUnfairLock<[String: Data]>(initialState: [:])

    func set(_ data: Data, for account: String) {
        values.withLock { $0[account] = data }
    }

    func get(account: String) -> Data? {
        values.withLock { $0[account] }
    }
}

final class BoundaryKeychainManager: @unchecked Sendable {
    private let backend: InMemoryKeychainBackend

    init(backend: InMemoryKeychainBackend) {
        self.backend = backend
    }
}

private struct PersistedStoreSnapshot: Codable, Sendable {
    var ratings: [String: StoredLocalRating] = [:]
    var mutualMatchesByPair: [String: [String]] = [:]
}

final class SQLCipherBoundaryStore: @unchecked Sendable {
    private static let sharedSnapshots = OSAllocatedUnfairLock<[String: PersistedStoreSnapshot]>(
        initialState: [:]
    )

    private let databaseURL: URL
    private let snapshotKey: String
    private let snapshotURL: URL
    private let keychain: BoundaryKeychainManager
    private let keyAccount: String

    init(
        databaseURL: URL,
        keychain: BoundaryKeychainManager,
        keyAccount: String
    ) throws {
        self.databaseURL = databaseURL
        self.snapshotKey = databaseURL.standardizedFileURL.path
        self.snapshotURL = databaseURL.appendingPathExtension("fixture.json")
        self.keychain = keychain
        self.keyAccount = keyAccount

        let diskSnapshot: PersistedStoreSnapshot? = {
            guard FileManager.default.fileExists(atPath: snapshotURL.path),
                  let data = try? Data(contentsOf: snapshotURL) else {
                return nil
            }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try? decoder.decode(PersistedStoreSnapshot.self, from: data)
        }()

        Self.sharedSnapshots.withLock { map in
            if let diskSnapshot {
                map[self.snapshotKey] = diskSnapshot
            } else if map[self.snapshotKey] == nil {
                map[self.snapshotKey] = PersistedStoreSnapshot()
            }
        }

        if !FileManager.default.fileExists(atPath: databaseURL.path) {
            try? Data("boundary-store:\(keyAccount)\n".utf8).write(to: databaseURL, options: .atomic)
        }
    }

    private func persistDiskLocked(_ snapshot: PersistedStoreSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let encoded = try? encoder.encode(snapshot) {
            try? encoded.write(to: snapshotURL, options: .atomic)
        }
    }

    func upsertLocalRating(_ rating: StoredLocalRating) throws {
        Self.sharedSnapshots.withLock { map in
            var snap = map[self.snapshotKey] ?? PersistedStoreSnapshot()
            snap.ratings[rating.itemID] = rating
            map[self.snapshotKey] = snap
            self.persistDiskLocked(snap)
        }
    }

    @discardableResult
    func reconcileMutualMatches(
        pairID: String,
        catalogVersion: Int,
        confirmedMutualItemIDs: [String],
        timestamp: Date
    ) throws -> [String] {
        _ = (catalogVersion, timestamp)
        let sorted = confirmedMutualItemIDs.sorted()
        Self.sharedSnapshots.withLock { map in
            var snap = map[self.snapshotKey] ?? PersistedStoreSnapshot()
            snap.mutualMatchesByPair[pairID] = sorted
            map[self.snapshotKey] = snap
            self.persistDiskLocked(snap)
        }
        return sorted
    }

    func matches(for pairID: String) -> [String] {
        Self.sharedSnapshots.withLock { map in
            map[self.snapshotKey]?.mutualMatchesByPair[pairID] ?? []
        }
    }

    func close() {}
}

private struct CoordinatorTestFixtureState: @unchecked Sendable {
    var stores: [ObjectIdentifier: SQLCipherBoundaryStore] = [:]
    var pairedIDs: [ObjectIdentifier: String] = [:]
    var catalogs: [ObjectIdentifier: [CatalogPromptMetadata]] = [:]
    var unlockers: [ObjectIdentifier: any BiometricUnlocking] = [:]
}

extension BoundaryAppCoordinator {
    private static let fixtureLock = OSAllocatedUnfairLock<CoordinatorTestFixtureState>(
        initialState: CoordinatorTestFixtureState()
    )

    convenience init(
        displayName: String,
        databaseURL: URL,
        keychain: BoundaryKeychainManager,
        keyAccount: String,
        catalogVersion: Int,
        catalogItems: [CatalogPromptMetadata],
        biometricUnlocker: (any BiometricUnlocking)?
    ) throws {
        _ = (displayName, catalogVersion)
        self.init()
        let store = try SQLCipherBoundaryStore(
            databaseURL: databaseURL,
            keychain: keychain,
            keyAccount: keyAccount
        )
        let key = ObjectIdentifier(self)
        Self.fixtureLock.withLock { state in
            state.stores[key] = store
            state.catalogs[key] = catalogItems
            if let biometricUnlocker {
                state.unlockers[key] = biometricUnlocker
            }
        }
    }

    private func recordPairedID(_ pairID: String) {
        let key = ObjectIdentifier(self)
        Self.fixtureLock.withLock { state in
            state.pairedIDs[key] = pairID
        }
    }

    private func snapshotFixtureState() -> (
        unlocker: (any BiometricUnlocking)?,
        pairID: String?,
        catalog: [CatalogPromptMetadata],
        store: SQLCipherBoundaryStore?
    ) {
        let key = ObjectIdentifier(self)
        return Self.fixtureLock.withLock { state in
            (
                state.unlockers[key],
                state.pairedIDs[key],
                state.catalogs[key] ?? [],
                state.stores[key]
            )
        }
    }

    func handlePairingCompleted(_ record: PairingRecord, sharedSecret: SharedSecret) async {
        _ = sharedSecret
        recordPairedID(record.pairID)
    }

    func unlockVaultWithBiometrics() async {
        let fixture = snapshotFixtureState()
        guard let unlocker = fixture.unlocker else {
            deckViewModel.isLocked = true
            deckViewModel.allItems = []
            deckViewModel.visibleItems = []
            syncErrorMessage = "Biometric authentication failed; standby cover active."
            return
        }

        do {
            let ok = try await unlocker.authenticateUser(
                reason: "Unlock mutual boundary matches",
                allowPasscodeFallback: false
            )
            guard ok else {
                deckViewModel.isLocked = true
                deckViewModel.allItems = []
                deckViewModel.visibleItems = []
                syncErrorMessage = "Biometric authentication failed; standby cover active."
                return
            }

            let matchedIDs: [String]
            if let pairID = fixture.pairID, let store = fixture.store {
                matchedIDs = store.matches(for: pairID)
            } else {
                matchedIDs = []
            }

            let catalogByID = Dictionary(uniqueKeysWithValues: fixture.catalog.map { ($0.itemID, $0) })
            let items = matchedIDs.map { id in
                BoundaryDeckItem(id: id, title: catalogByID[id]?.title ?? id)
            }
            deckViewModel.allItems = items
            deckViewModel.visibleItems = items
            deckViewModel.currentIndex = 0
            deckViewModel.isLocked = false
            syncErrorMessage = nil
        } catch {
            deckViewModel.isLocked = true
            deckViewModel.allItems = []
            deckViewModel.visibleItems = []
            syncErrorMessage = "Biometric authentication failed; standby cover active."
        }
    }

    func stopAll() {
        cancelIdleLockTimer()
        let key = ObjectIdentifier(self)
        let removedStore = Self.fixtureLock.withLock { state -> SQLCipherBoundaryStore? in
            state.pairedIDs.removeValue(forKey: key)
            state.catalogs.removeValue(forKey: key)
            state.unlockers.removeValue(forKey: key)
            return state.stores.removeValue(forKey: key)
        }
        removedStore?.close()
    }
}
