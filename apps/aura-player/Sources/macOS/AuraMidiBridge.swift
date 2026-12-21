import CoreMIDI
import Foundation

final class AuraMidiBridge: @unchecked Sendable {
    private var client = MIDIClientRef()
    private var inputPort = MIDIPortRef()
    private let onNoteOn: @Sendable (UInt8, Float) -> Void
    private let onNoteOff: @Sendable (UInt8) -> Void

    init(
        onNoteOn: @escaping @Sendable (UInt8, Float) -> Void,
        onNoteOff: @escaping @Sendable (UInt8) -> Void
    ) {
        self.onNoteOn = onNoteOn
        self.onNoteOff = onNoteOff
        setup()
    }

    deinit {
        if inputPort != 0 { MIDIPortDispose(inputPort) }
        if client != 0 { MIDIClientDispose(client) }
    }

    private func setup() {
        let status = MIDIClientCreateWithBlock("com.wonderland.AuraPlayer.midi" as CFString, &client) { _ in }
        guard status == noErr else { return }

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let portStatus = MIDIInputPortCreateWithProtocol(
            client,
            "AuraPad64Input" as CFString,
            ._1_0,
            &inputPort,
            { eventList, refCon in
                guard let refCon else { return }
                let bridge = Unmanaged<AuraMidiBridge>.fromOpaque(refCon).takeUnretainedValue()
                let list = eventList.pointee
                var packet = list.packet
                for _ in 0..<list.numPackets {
                    let wordCount = Int(packet.wordCount)
                    if wordCount > 0 {
                        let word = packet.words.0
                        let statusByte = UInt8((word >> 16) & 0xFF)
                        let data1 = UInt8((word >> 8) & 0xFF)
                        let data2 = UInt8(word & 0xFF)
                        let msgType = statusByte & 0xF0
                        if msgType == 0x90 {
                            if data2 == 0 {
                                bridge.onNoteOff(data1)
                            } else {
                                bridge.onNoteOn(data1, Float(data2) / 127.0)
                            }
                        } else if msgType == 0x80 {
                            bridge.onNoteOff(data1)
                        } else if msgType == 0xA0 {
                            bridge.onNoteOn(data1, max(0.1, Float(data2) / 127.0))
                        }
                    }
                    packet = nextEventPacket(after: packet)
                }
            }
        )
        guard portStatus == noErr else { return }

        let sourceCount = MIDIGetNumberOfSources()
        for idx in 0..<sourceCount {
            let src = MIDIGetSource(idx)
            if src != 0 {
                MIDIPortConnectSource(inputPort, src, selfPtr)
            }
        }
    }
}

private func nextEventPacket(after packet: MIDIEventPacket) -> MIDIEventPacket {
    var copy = packet
    return withUnsafePointer(to: &copy) { ptr in
        let nextPtr = CoreMIDI.MIDIEventPacketNext(ptr)
        return nextPtr.pointee
    }
}
