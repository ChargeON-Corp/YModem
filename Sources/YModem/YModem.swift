import Foundation

public final class YModem {
    // MARK: - Constants

    static let PACKET_SIZE = 128
    static let PACKET_1K_SIZE = 1024

    static let SOH: UInt8 = 0x01
    static let STX: UInt8 = 0x02
    static let EOT: UInt8 = 0x04
    static let ACK: UInt8 = 0x06
    static let NAK: UInt8 = 0x15
    static let STOP: UInt8 = 0x41

    // MARK: - State

    private var status: OTAStatus = .none
    private var indexPacket: Int = 0
    private var indexPacketCache: Int = -1
    private var packetArray: [Data] = []

    private var yModemType: YModemType

    public init(type: YModemType = .soh) {
        self.yModemType = type
        resetState()
    }

    public func resetState() {
        status = .none
        indexPacket = 0
        indexPacketCache = -1
    }

    // MARK: - Update

    public func performUpdate(
        status input: OrderStatus,
        fileName: String,
        fileData: Data,
        complete: (_ current: Int, _ total: Int, _ data: Data?, _ msg: String) -> Void
    ) {
        var tips = ""
        var record: Data?

        switch input {
        case .c:
            if status == .binOrderDone { break }
            record = autoFirstPacket(fileName: fileName, fileData: fileData)
            status = .firstOrder

        case .first:
            if status == .firstOrder, indexPacket != indexPacketCache {
                if packetArray.isEmpty {
                    packetArray = autoPackets(fileData: fileData)
                }
                record = packetArray[indexPacket]
                indexPacketCache = indexPacket
                status = .binOrder
                tips = "Running..."
            }

            if status == .binOrderDone, indexPacket >= packetArray.count {
                record = prepareEndPacket()
                resetState()
                tips = "Finish"
            }

        case .ack:
            if status == .binOrder {
                indexPacket += 1

                if indexPacket < packetArray.count {
                    record = packetArray[indexPacket]
                    status = .binOrder
                } else {
                    record = Data([Self.EOT])
                    status = .eot
                }
                tips = "Running..."

            } else if status == .eot {
                record = prepareEndPacket()
                status = .end
                tips = "Finish"
            }

        case .nak:
            if status == .eot {
                record = Data([Self.EOT])
                status = .binOrderDone
            } else {
                record = Data([Self.STOP])
                tips = "Update Fail..."
            }

        default:
            break
        }

        complete(indexPacket, packetArray.count, record, tips)
    }
}

private extension YModem {
    func autoFirstPacket(fileName: String, fileData: Data) -> Data {
        var data = Data(count: 133)

        data[0] = Self.SOH
        data[1] = 0x00
        data[2] = 0xff

        let nameData = fileName.data(using: .utf8)!
        data.replaceSubrange(3..<3+nameData.count, with: nameData)

        let sizeStr = "\(fileData.count)"
        let sizeData = sizeStr.data(using: .ascii)!
        let start = 3+nameData.count+1
        data.replaceSubrange(start..<start+sizeData.count, with: sizeData)

        let crc = crc16(data.subdata(in: 3..<(data.count-2)))
        data[data.count-2] = crc.high
        data[data.count-1] = crc.low

        return data
    }

    func autoPackets(fileData: Data) -> [Data] {
        let size = (yModemType == .stx) ? Self.PACKET_1K_SIZE : Self.PACKET_SIZE

        var packets: [Data] = []
        var index: UInt8 = 1

        var offset = 0
        while offset < fileData.count {
            let chunkSize = min(size, fileData.count-offset)
            let chunk = fileData.subdata(in: offset..<offset+chunkSize)

            var packet = Data(count: size+5)

            packet[0] = yModemType.value
            packet[1] = index
            packet[2] = ~index

            packet.replaceSubrange(3..<3+chunk.count, with: chunk)

            if chunk.count < size {
                packet.replaceSubrange(3+chunk.count..<3+size, with: [UInt8](repeating: 0x1a, count: size-chunk.count))
            }

            let crc = crc16(packet.subdata(in: 3..<(packet.count-2)))
            packet[packet.count-2] = crc.high
            packet[packet.count-1] = crc.low

            packets.append(packet)

            offset += size
            index += 1
        }

        return packets
    }

    func prepareEndPacket() -> Data {
        var packet = Data(count: Self.PACKET_SIZE+5)

        packet[0] = Self.SOH
        packet[1] = 0x00
        packet[2] = 0xff

        let crc = crc16(packet.subdata(in: 3..<(packet.count-2)))
        packet[packet.count-2] = crc.high
        packet[packet.count-1] = crc.low

        return packet
    }
}

private extension YModem {
    func crc16(_ data: Data) -> (high: UInt8, low: UInt8) {
        var crc: UInt16 = 0x0000

        for byte in data {
            crc ^= UInt16(byte) << 8

            for _ in 0..<8 {
                if (crc & 0x8000) != 0 {
                    crc = (crc << 1) ^ 0x1021
                } else {
                    crc <<= 1
                }
            }
        }

        return (UInt8((crc >> 8) & 0xff), UInt8(crc & 0xff))
    }
}
