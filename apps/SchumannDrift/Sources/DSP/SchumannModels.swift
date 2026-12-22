import Foundation
import CryptoKit

public enum TrajectoryMode: String, CaseIterable, Codable, Sendable {
    case downshiftReverse = "Downshift & Reverse"
    case downshiftOnly = "Downshift Only"
    case reverseOnly = "Reverse Only"

    public var badgeLabel: String {
        switch self {
        case .downshiftReverse: return "CYCLE"
        case .downshiftOnly: return "DESCEND"
        case .reverseOnly: return "ASCEND"
        }
    }
}

public enum SchumannMode: Int, CaseIterable, Identifiable, Sendable {
    case mode1 = 1
    case mode2 = 2
    case mode3 = 3
    case mode4 = 4
    case mode5 = 5

    public var id: Int { rawValue }

    public var frequencyHz: Double {
        switch self {
        case .mode1: return 7.83
        case .mode2: return 14.1
        case .mode3: return 20.3
        case .mode4: return 26.4
        case .mode5: return 32.5
        }
    }

    public var label: String {
        switch self {
        case .mode1: return "M1 · 7.83 Hz (Fundamental)"
        case .mode2: return "M2 · 14.1 Hz"
        case .mode3: return "M3 · 20.3 Hz"
        case .mode4: return "M4 · 26.4 Hz (Reference)"
        case .mode5: return "M5 · 32.5 Hz (Reference)"
        }
    }

    /// Higher-order ELF modes best kept as reference presets or glossary entries.
    public static let referencePresets: [SchumannMode] = [.mode4, .mode5]
}

public struct SchumannBaseline: Equatable, Sendable {
    var modeIndex: Int = 0
<<<<<<< HEAD
    var startBeatHz: Double = SchumannMode.mode2.frequencyHz
    var targetSchumannHz: Double = SchumannMode.mode1.frequencyHz
=======
    var startBeatHz: Double = 14.1
    var targetSchumannHz: Double = 7.83
>>>>>>> eebd63ae8 (fix(SchumannDrift): align baseline startBeatHz to 14.1 Hz Mode 2)
    var carrierFreqHz: Double = 174.0
    var descentMinutes: Double = 12.0
    var anchorMinutes: Double = 24.0
    var reverseMinutes: Double = 12.0

    var binauralCarrier: Double = 0.65
    var dyadicDrones: Double = 0.35
    var pinkNoiseFloor: Double = 0.20
    var isochronicPulse: Double = 0.25

    static let standard = SchumannBaseline()
}

public struct SchumannPresetConfig: Codable, Sendable, Equatable {
    public var startBeatHz: Double
    public var targetBeatHz: Double
    public var reverseBeatHz: Double
    public var carrierHz: Double
    public var downshiftMinutes: Double
    public var anchorMinutes: Double
    public var reverseMinutes: Double
    public var mode: TrajectoryMode
    public var binauralGain: Float
    public var droneGain: Float
    public var noiseGain: Float
    public var isochronicGain: Float
    public var breathPaceBpm: Double
    public var microJitterEnabled: Bool

    public static let factoryDefault = SchumannPresetConfig(
        startBeatHz: 14.1,
        targetBeatHz: 7.83,
        reverseBeatHz: SchumannMode.mode3.frequencyHz,
        carrierHz: 174.0,
        downshiftMinutes: 12.0,
        anchorMinutes: 24.0,
        reverseMinutes: 12.0,
        mode: .downshiftReverse,
        binauralGain: 0.65,
        droneGain: 0.35,
        noiseGain: 0.20,
        isochronicGain: 0.25,
        breathPaceBpm: 5.5,
        microJitterEnabled: true
    )

    public var totalDurationMinutes: Double {
        switch mode {
        case .downshiftReverse:
            return downshiftMinutes + anchorMinutes + reverseMinutes
        case .downshiftOnly:
            return downshiftMinutes + anchorMinutes
        case .reverseOnly:
            return reverseMinutes + anchorMinutes
        }
    }

    public func computeRecipeHash() -> String {
        let payload = String(
            format: "%.3f|%.3f|%.3f|%.2f|%.2f|%.2f|%.2f|%@|%.3f|%.3f|%.3f|%.3f|%.2f|%@",
            startBeatHz,
            targetBeatHz,
            reverseBeatHz,
            carrierHz,
            downshiftMinutes,
            anchorMinutes,
            reverseMinutes,
            mode.rawValue,
            binauralGain,
            droneGain,
            noiseGain,
            isochronicGain,
            breathPaceBpm,
            microJitterEnabled ? "1" : "0"
        )
        let digest = SHA256.hash(data: Data(payload.utf8))
        return digest.compactMap { String(format: "%02x", $0) }.joined()
    }
}

public final class ConfigStore: Sendable {
    public static let shared = ConfigStore()
    private let key = "com.wonderland.SchumannDrift.config.v1"

    public func save(_ config: SchumannPresetConfig) {
        if let encoded = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(encoded, forKey: key)
        }
    }

    public func load() -> SchumannPresetConfig {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode(SchumannPresetConfig.self, from: data) else {
            return .factoryDefault
        }
        return decoded
    }
}

public struct LoggedSessionRecord: Codable, Identifiable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let durationSeconds: Double
    public let targetBeatHz: Double
    public let carrierHz: Double
    public let recipeHash: String
    public let completionStatus: String
    public let segmentResetCount: Int

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        durationSeconds: Double,
        targetBeatHz: Double,
        carrierHz: Double,
        recipeHash: String,
        completionStatus: String,
        segmentResetCount: Int = 0
    ) {
        self.id = id
        self.timestamp = timestamp
        self.durationSeconds = durationSeconds
        self.targetBeatHz = targetBeatHz
        self.carrierHz = carrierHz
        self.recipeHash = recipeHash
        self.completionStatus = completionStatus
        self.segmentResetCount = segmentResetCount
    }

    private enum CodingKeys: String, CodingKey {
        case id, timestamp, durationSeconds, targetBeatHz, carrierHz, recipeHash, completionStatus, segmentResetCount
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        timestamp = try c.decode(Date.self, forKey: .timestamp)
        durationSeconds = try c.decode(Double.self, forKey: .durationSeconds)
        targetBeatHz = try c.decode(Double.self, forKey: .targetBeatHz)
        carrierHz = try c.decode(Double.self, forKey: .carrierHz)
        recipeHash = try c.decode(String.self, forKey: .recipeHash)
        completionStatus = try c.decode(String.self, forKey: .completionStatus)
        segmentResetCount = try c.decodeIfPresent(Int.self, forKey: .segmentResetCount) ?? 0
    }
}

public final class SessionLedgerStore: @unchecked Sendable {
    public static let shared = SessionLedgerStore()
    private let storageKey = "com.wonderland.SchumannDrift.ledger.v1"
    private let lock = NSLock()

    public func appendRecord(_ record: LoggedSessionRecord) {
        lock.lock()
        defer { lock.unlock() }
        var current = fetchRecordsUnlocked()
        current.insert(record, at: 0)
        if current.count > 100 {
            current = Array(current.prefix(100))
        }
        if let data = try? JSONEncoder().encode(current) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    public func fetchRecords() -> [LoggedSessionRecord] {
        lock.lock()
        defer { lock.unlock() }
        return fetchRecordsUnlocked()
    }

    private func fetchRecordsUnlocked() -> [LoggedSessionRecord] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let list = try? JSONDecoder().decode([LoggedSessionRecord].self, from: data) else {
            return []
        }
        return list
    }

    public func exportJson() -> String {
        let list = fetchRecords()
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let data = try? encoder.encode(list), let string = String(data: data, encoding: .utf8) {
            return string
        }
        return "[]"
    }
}

public enum GlossaryCategory: String, CaseIterable, Sendable {
    case neurophysics = "Neurophysics"
    case acoustics = "Acoustic Engineering"
    case trajectory = "Trajectory & Splines"
    case safety = "Auditory Safety"
}

public struct GlossaryTerm: Identifiable, Sendable {
    public var id: String { symbol }
    public let symbol: String
    public let title: String
    public let category: GlossaryCategory
    public let formula: String
    public let narrative: String
    public let telemetryKey: String
}

public final class GlossaryCatalog: Sendable {
    public static let shared = GlossaryCatalog()

    public let items: [GlossaryTerm] = [
        GlossaryTerm(
            symbol: "f_b",
            title: "Binaural Beat Entrainment",
            category: .neurophysics,
            formula: "f_L = f_c - f_b / 2,   f_R = f_c + f_b / 2",
            narrative: "Superimposes two coherent sinusoids separated by a target frequency across stereo channels. The superior olivary complex phase-locks to the frequency difference, triggering Frequency Following Response (FFR) across cortical neural networks.",
            telemetryKey: "BEAT"
        ),
        GlossaryTerm(
            symbol: "f_0",
            title: "Fundamental Schumann Resonance",
            category: .neurophysics,
            formula: "f_0 = c / (2π · a_E) ≈ 7.83 Hz",
            narrative: "The fundamental electromagnetic standing wave of the Earth-ionosphere cavity. Serving as our central neurological attractor, it anchors hippocampal-thalamocortical loops into deep contemplative stillness.",
            telemetryKey: "TARGET"
        ),
        GlossaryTerm(
            symbol: "H_n",
            title: "Dyadic Harmonic Drone Cascade",
            category: .acoustics,
            formula: "H_n = { 4·f_0, 8·f_0, 16·f_0, 32·f_0 } = { 31.32, 62.64, 125.28, 250.56 } Hz",
            narrative: "Phase-aligned musical octaves grounded on 7.83 Hz. High frequencies drift dynamically across a ±220 µs interaural time delay (ITD) horizon to foster expansive spatial auditory immersion.",
            telemetryKey: "DRONE"
        ),
        GlossaryTerm(
            symbol: "S_p(f)",
            title: "Pink Noise & Isochronic Entrainment",
            category: .acoustics,
            formula: "S_p(f) ∝ 1 / f,   V_iso(t) = 0.5 · (1 - cos(2π · f_b · t))",
            narrative: "Spectral density inversely proportional to frequency, synthesized via a 7-tap Paul Kellet filter and carved with a -5 dB dynamic biquad notch at carrier frequency f_c to guarantee binaural clarity.",
            telemetryKey: "NOISE"
        ),
        GlossaryTerm(
            symbol: "C^1",
            title: "Smoothstep Cubic Trajectory",
            category: .trajectory,
            formula: "S(u) = 3u^2 - 2u^3,   u = (t - t_0) / Δt",
            narrative: "Guarantees zero instantaneous acceleration (d²f/dt² = 0) at phase transitions. Eliminates auditory vertigo or abrupt frequency shifts during descent and ascent phases.",
            telemetryKey: "TRAJ"
        ),
        GlossaryTerm(
            symbol: "Ψ_resp",
            title: "Cardiac Coherence Respiratory Envelope",
            category: .neurophysics,
            formula: "Ψ_resp(t) = 1.0 + M_resp · sin(2π · f_resp · t),   f_resp: 0.0917 ➔ 0.125 Hz",
            narrative: "Subtle 1.8 dB amplitude swell synced to a 5.5 BPM resting breath cycle. Naturally accelerates toward 7.5 BPM during Reverse Ascent to prime wakefulness and sympathetic balance.",
            telemetryKey: "BREATH"
        ),
        GlossaryTerm(
            symbol: "ITD_drift",
            title: "Micro-ITD Spatial Modulation",
            category: .acoustics,
            formula: "Δτ(t) = 220 µs · sin(2π · 0.03 · t)",
            narrative: "Modulates the interaural time difference of upper harmonic partials at 0.03 Hz. Emulates gentle head rotations and prevents neural habituation during prolonged entrainment.",
            telemetryKey: "SPATIAL"
        ),
        GlossaryTerm(
            symbol: "L_lim",
            title: "ISO 226 Compensation & Safety Limiter",
            category: .safety,
            formula: "A_out = min(A_raw, 10^(-1.0 / 20) ≈ 0.891)",
            narrative: "Equal-loudness curve attenuation for carrier pairs coupled with an instantaneous brickwall peak limiter clamping samples at -1.0 dBFS to preclude hardware clipping and transducer distortion.",
            telemetryKey: "LIMITER"
        )
    ]
}
