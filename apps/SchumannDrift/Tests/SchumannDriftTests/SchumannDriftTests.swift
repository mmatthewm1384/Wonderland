import XCTest
@testable import SchumannDrift

final class SchumannDriftTests: XCTestCase {

    func testC1SmoothstepBoundaryConditions() {
        let fStart = 14.1
        let fTarget = 7.83

        func evaluate(u: Double) -> Double {
            let clamped = max(0.0, min(1.0, u))
            let s = clamped * clamped * (3.0 - 2.0 * clamped)
            return fStart + (fTarget - fStart) * s
        }

        XCTAssertEqual(evaluate(u: 0.0), 14.1, accuracy: 1e-6)
        XCTAssertEqual(evaluate(u: 1.0), 7.83, accuracy: 1e-6)
        XCTAssertEqual(evaluate(u: 0.5), (14.1 + 7.83) * 0.5, accuracy: 1e-6)
    }

    func testTrajectoryDurationCalculations() {
        var config = SchumannPresetConfig.factoryDefault
        config.downshiftMinutes = 10.0
        config.anchorMinutes = 20.0
        config.reverseMinutes = 10.0

        config.mode = .downshiftReverse
        XCTAssertEqual(config.totalDurationMinutes, 40.0)

        config.mode = .downshiftOnly
        XCTAssertEqual(config.totalDurationMinutes, 30.0)

        config.mode = .reverseOnly
        XCTAssertEqual(config.totalDurationMinutes, 30.0)
    }

    func testRecipeFingerprintDeterminism() {
        let config1 = SchumannPresetConfig.factoryDefault
        let config2 = SchumannPresetConfig.factoryDefault
        XCTAssertEqual(config1.computeRecipeHash(), config2.computeRecipeHash())

        var modified = config1
        modified.carrierHz = 216.0
        XCTAssertNotEqual(config1.computeRecipeHash(), modified.computeRecipeHash())
    }

    func testConfigStoreRoundtrip() {
        let store = ConfigStore.shared
        var custom = SchumannPresetConfig.factoryDefault
        custom.carrierHz = 250.0
        custom.startBeatHz = 16.0
        store.save(custom)

        let loaded = store.load()
        XCTAssertEqual(loaded.carrierHz, 250.0)
        XCTAssertEqual(loaded.startBeatHz, 16.0)

        store.save(.factoryDefault)
    }

    func testSessionLedgerStoreCapacityTest() {
        let ledger = SessionLedgerStore.shared
        let initialCount = ledger.fetchRecords().count
        let record = LoggedSessionRecord(
            durationSeconds: 120.0,
            targetBeatHz: 7.83,
            carrierHz: 174.0,
            recipeHash: "test-hash-vector",
            completionStatus: "TEST_PASS"
        )
        ledger.appendRecord(record)
        let updated = ledger.fetchRecords()
        XCTAssertEqual(updated.count, min(100, initialCount + 1))
        XCTAssertEqual(updated.first?.completionStatus, "TEST_PASS")
    }

    func testPinkNoiseBoundsAndDeterminism() {
        var genA = PinkNoiseGenerator(seed: 42)
        var genB = PinkNoiseGenerator(seed: 42)

        var maxAbsA = 0.0
        for i in 0..<2048 {
            let sampleA = genA.tick()
            let sampleB = genB.tick()
            XCTAssertTrue(sampleA.isFinite && sampleB.isFinite)
            XCTAssertEqual(sampleA, sampleB, accuracy: 1e-12, "Mismatch at sample \(i)")
            maxAbsA = max(maxAbsA, abs(sampleA))
        }
        XCTAssertGreaterThan(maxAbsA, 0.0)
        XCTAssertLessThan(maxAbsA, 1.0)
    }

    func testBiquadNotchAttenuatesCenterFrequency() {
        let sampleRate = 48000.0
        let centerFreq = 174.0
        let twoPi = 2.0 * Double.pi

        var notch = BiquadNotch()
        notch.configurePeaking(sampleRate: sampleRate, centerFreq: centerFreq, gainDb: -12.0, q: 4.0)

        var energy = 0.0
        for n in 0..<4800 {
            let t = Double(n) / sampleRate
            let tone = sin(twoPi * centerFreq * t)
            let (outL, _) = notch.process(left: tone, right: tone)
            if n >= 2400 {
                energy += outL * outL
            }
        }
        let rms = sqrt(energy / 2400.0)
        XCTAssertLessThan(rms, 0.35)
    }

    func testAtomicDspConduitSnapshot() {
        let conduit = AtomicDspConduit()
        conduit.update { p in
            p.currentBeatHz = 7.83
            p.carrierHz = 216.0
        }
        let snap = conduit.snapshot()
        XCTAssertEqual(snap.currentBeatHz, 7.83, accuracy: 1e-6)
        XCTAssertEqual(snap.carrierHz, 216.0, accuracy: 1e-6)
    }

    func testSchumannModeReferenceFrequencies() {
        XCTAssertEqual(SchumannMode.mode1.frequencyHz, 7.83, accuracy: 0.0001)
        XCTAssertEqual(SchumannMode.mode2.frequencyHz, 14.1, accuracy: 0.0001)
        XCTAssertEqual(SchumannMode.mode3.frequencyHz, 20.3, accuracy: 0.0001)
        XCTAssertEqual(SchumannMode.mode4.frequencyHz, 26.4, accuracy: 0.0001)
        XCTAssertEqual(SchumannMode.mode5.frequencyHz, 32.5, accuracy: 0.0001)
        XCTAssertEqual(SchumannMode.referencePresets, [.mode4, .mode5])
    }

    func testBaselineStandardMatchesSchumannModes() {
        let baseline = SchumannBaseline.standard
        XCTAssertEqual(baseline.startBeatHz, SchumannMode.mode2.frequencyHz, accuracy: 0.0001)
        XCTAssertEqual(baseline.targetSchumannHz, SchumannMode.mode1.frequencyHz, accuracy: 0.0001)
    }

    func testFactoryDefaultPresetMatchesSchumannModes() {
        let preset = SchumannPresetConfig.factoryDefault
        XCTAssertEqual(preset.startBeatHz, SchumannMode.mode2.frequencyHz, accuracy: 0.0001)
        XCTAssertEqual(preset.targetBeatHz, SchumannMode.mode1.frequencyHz, accuracy: 0.0001)
        XCTAssertEqual(preset.reverseBeatHz, SchumannMode.mode3.frequencyHz, accuracy: 0.0001)
    }
}
