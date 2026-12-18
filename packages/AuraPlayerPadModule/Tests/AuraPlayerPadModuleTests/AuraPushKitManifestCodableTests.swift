import Foundation
import Testing
@testable import AuraPlayerPadModule

@Suite("pop-edm-emo-punk-16.json Codable & Trim Advisories")
struct AuraPushKitManifestCodableTests {
    @Test("Codable round-trip preserves manifest and advisories")
    func codableRoundTrip() throws {
        let pads = (0..<16).map { idx in
            let trim = idx == 0 ? -10.5 : -6.0
            return AuraPadSpec(id: idx, label: "Pad \(idx)", midiNote: UInt8(36 + idx), trimDB: trim, source: .proceduralFallback(frequencyHz: 220.0, waveform: .triangle))
        }
        let original = AuraPushKitManifest(kitID: "pop-edm-emo-punk-16", name: "Pop / EDM / Emo-Punk 16", targetLUFS: -16.0, scale: .aMinor, pads: pads)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AuraPushKitManifest.self, from: data)
        try decoded.validate()
        #expect(decoded.trimWarnings() == [PadTrimAdvisory(padID: 0, trimDB: -10.5)])
    }
}
