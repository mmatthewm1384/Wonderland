import Foundation
import Testing
@testable import AuraPlayerPadModule

@Suite("AuraPushKitManifest Validation & Fallback Flags")
struct AuraPushKitManifestTests {
    private func makePad(id: Int, trimDB: Double = -6.0) -> AuraPadSpec {
        AuraPadSpec(id: id, label: "Pad \(id)", midiNote: UInt8(36 + id), trimDB: trimDB, source: .proceduralFallback(frequencyHz: 110.0, waveform: .sine))
    }

    @Test("Rejects invalid pad counts below and above 16", arguments: [0, 1, 15, 17])
    func rejectsInvalidPadCount(actualCount: Int) {
        let pads = (0..<actualCount).map { makePad(id: $0 % 16) }
        let manifest = AuraPushKitManifest(kitID: "pop-edm-emo-punk-16", name: "Kit", targetLUFS: -16.0, scale: .aMinor, pads: pads)
        #expect(throws: AuraPushKitManifest.ValidationError.invalidPadCount(actual: actualCount, expected: 16)) {
            try manifest.validate()
        }
    }

    @Test("Rejects duplicate pad IDs")
    func rejectsDuplicatePadIDs() {
        var pads = (0..<16).map { makePad(id: $0) }
        pads[15] = makePad(id: 2)
        let manifest = AuraPushKitManifest(kitID: "pop-edm-emo-punk-16", name: "Kit", targetLUFS: -16.0, scale: .aMinor, pads: pads)
        #expect(throws: AuraPushKitManifest.ValidationError.duplicatePadIDs([2])) {
            try manifest.validate()
        }
    }

    @Test("Enforces dB trim bounds", arguments: [-12.01, 0.1])
    func rejectsTrimOutOfBounds(trimDB: Double) {
        var pads = (0..<16).map { makePad(id: $0) }
        pads[5] = makePad(id: 5, trimDB: trimDB)
        let manifest = AuraPushKitManifest(kitID: "pop-edm-emo-punk-16", name: "Kit", targetLUFS: -16.0, scale: .aMinor, pads: pads)
        #expect(throws: AuraPushKitManifest.ValidationError.trimOutOfBounds(padID: 5, trimDB: trimDB)) {
            try manifest.validate()
        }
    }
}
