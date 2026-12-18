import Foundation

public enum PadChokeGroup: Hashable, Sendable, Codable {
    case none
    case group(Int)
}

public struct ScaleLock: Hashable, Sendable, Codable {
    public let rootMidiNote: UInt8
    public let intervals: [UInt8]

    public init(rootMidiNote: UInt8, intervals: [UInt8]) {
        self.rootMidiNote = rootMidiNote
        self.intervals = intervals
    }

    public static let aMinor = ScaleLock(rootMidiNote: 57, intervals: [0, 2, 3, 5, 7, 8, 10])
    public static let cMajor = ScaleLock(rootMidiNote: 60, intervals: [0, 2, 4, 5, 7, 9, 11])
}

public enum PadSource: Hashable, Sendable, Codable {
    case stemURL(String)
    case proceduralFallback(frequencyHz: Double, waveform: Waveform)

    public enum Waveform: String, Hashable, Sendable, Codable {
        case sine
        case saw
        case triangle
        case noiseBurst
    }
}

public struct AuraPadSpec: Identifiable, Hashable, Sendable, Codable {
    public let id: Int
    public let label: String
    public let midiNote: UInt8
    public let trimDB: Double
    public let chokeGroup: PadChokeGroup
    public let source: PadSource

    public init(
        id: Int,
        label: String,
        midiNote: UInt8,
        trimDB: Double,
        chokeGroup: PadChokeGroup = .none,
        source: PadSource
    ) {
        self.id = id
        self.label = label
        self.midiNote = midiNote
        self.trimDB = trimDB
        self.chokeGroup = chokeGroup
        self.source = source
    }
}

public struct AuraPushKitManifest: Hashable, Sendable, Codable {
    public static let expectedPadCount = 16

    public let kitID: String
    public let name: String
    public let targetLUFS: Double
    public let scale: ScaleLock
    public let pads: [AuraPadSpec]

    public enum ValidationError: Error, Equatable, Sendable {
        case invalidPadCount(actual: Int, expected: Int)
        case duplicatePadIDs([Int])
        case outOfRangeID(Int)
        case trimOutOfBounds(padID: Int, trimDB: Double)
    }

    public func validate() throws {
        guard pads.count == Self.expectedPadCount else {
            throw ValidationError.invalidPadCount(actual: pads.count, expected: Self.expectedPadCount)
        }
        var seen = Set<Int>()
        var dupes: [Int] = []
        for pad in pads {
            guard (0..<Self.expectedPadCount).contains(pad.id) else {
                throw ValidationError.outOfRangeID(pad.id)
            }
            if !seen.insert(pad.id).inserted {
                dupes.append(pad.id)
            }
            guard (-12.0...0.0).contains(pad.trimDB) else {
                throw ValidationError.trimOutOfBounds(padID: pad.id, trimDB: pad.trimDB)
            }
        }
        if !dupes.isEmpty {
            throw ValidationError.duplicatePadIDs(dupes.sorted())
        }
    }
}

public struct PadTrimAdvisory: Equatable, Sendable {
    public let padID: Int
    public let trimDB: Double
    public let recommendedRange: ClosedRange<Double> = -9.0 ... -4.0

    public var isWithinRecommendedRange: Bool {
        recommendedRange.contains(trimDB)
    }
}

public extension AuraPushKitManifest {
    func trimWarnings() -> [PadTrimAdvisory] {
        pads
            .sorted { $0.id < $1.id }
            .compactMap { pad in
                let range: ClosedRange<Double> = -9.0 ... -4.0
                guard !range.contains(pad.trimDB) else { return nil }
                return PadTrimAdvisory(padID: pad.id, trimDB: pad.trimDB)
            }
    }
}
