import Foundation

enum MetraRealtimeDecoder {
    static func decodeTripUpdates(_ data: Data) throws -> [RealtimeTripUpdate] {
        var reader = ProtobufReader(data: data)
        var trips: [RealtimeTripUpdate] = []

        while let field = try reader.nextField() {
            guard field.number == 2, case .bytes(let entityData) = field.value else { continue }
            if let trip = try decodeEntity(entityData) {
                trips.append(trip)
            }
        }
        return trips
    }

    private static func decodeEntity(_ data: Data) throws -> RealtimeTripUpdate? {
        var reader = ProtobufReader(data: data)
        var entityID = ""
        var tripUpdateData: Data?

        while let field = try reader.nextField() {
            switch (field.number, field.value) {
            case (1, .bytes(let value)):
                entityID = String(decoding: value, as: UTF8.self)
            case (3, .bytes(let value)):
                tripUpdateData = value
            default:
                continue
            }
        }

        guard let tripUpdateData else { return nil }
        return try decodeTripUpdate(tripUpdateData, entityID: entityID)
    }

    private static func decodeTripUpdate(
        _ data: Data,
        entityID: String
    ) throws -> RealtimeTripUpdate? {
        var reader = ProtobufReader(data: data)
        var tripID = ""
        var routeID = ""
        var predictions: [RealtimeTripUpdate.StopPrediction] = []

        while let field = try reader.nextField() {
            switch (field.number, field.value) {
            case (1, .bytes(let descriptor)):
                (tripID, routeID) = try decodeTripDescriptor(descriptor)
            case (2, .bytes(let stopUpdate)):
                if let prediction = try decodeStopPrediction(stopUpdate) {
                    predictions.append(prediction)
                }
            default:
                continue
            }
        }

        guard !tripID.isEmpty, !routeID.isEmpty else { return nil }
        return RealtimeTripUpdate(
            id: entityID.isEmpty ? tripID : entityID,
            tripID: tripID,
            routeID: routeID,
            trainNumber: trainNumber(from: tripID),
            predictions: predictions
        )
    }

    private static func decodeTripDescriptor(_ data: Data) throws -> (String, String) {
        var reader = ProtobufReader(data: data)
        var tripID = ""
        var routeID = ""

        while let field = try reader.nextField() {
            switch (field.number, field.value) {
            case (1, .bytes(let value)):
                tripID = String(decoding: value, as: UTF8.self)
            case (5, .bytes(let value)):
                routeID = String(decoding: value, as: UTF8.self)
            default:
                continue
            }
        }
        return (tripID, routeID)
    }

    private static func decodeStopPrediction(
        _ data: Data
    ) throws -> RealtimeTripUpdate.StopPrediction? {
        var reader = ProtobufReader(data: data)
        var stopID = ""
        var arrival: StopEvent?
        var departure: StopEvent?

        while let field = try reader.nextField() {
            switch (field.number, field.value) {
            case (2, .bytes(let value)):
                arrival = try decodeStopEvent(value)
            case (3, .bytes(let value)):
                departure = try decodeStopEvent(value)
            case (4, .bytes(let value)):
                stopID = String(decoding: value, as: UTF8.self)
            default:
                continue
            }
        }

        guard !stopID.isEmpty else { return nil }
        return RealtimeTripUpdate.StopPrediction(
            stopID: stopID,
            arrival: arrival?.time,
            departure: departure?.time,
            delaySeconds: arrival?.delaySeconds ?? departure?.delaySeconds
        )
    }

    private struct StopEvent {
        let delaySeconds: Int?
        let time: Date?
    }

    private static func decodeStopEvent(_ data: Data) throws -> StopEvent {
        var reader = ProtobufReader(data: data)
        var delaySeconds: Int?
        var time: Date?

        while let field = try reader.nextField() {
            switch (field.number, field.value) {
            case (1, .varint(let value)):
                delaySeconds = Int(Int32(bitPattern: UInt32(truncatingIfNeeded: value)))
            case (2, .varint(let value)):
                time = Date(timeIntervalSince1970: TimeInterval(value))
            default:
                continue
            }
        }
        return StopEvent(delaySeconds: delaySeconds, time: time)
    }

    private static func trainNumber(from tripID: String) -> String {
        let components = tripID.split(separator: "_")
        let trainComponent = components.count > 1 ? components[1] : components[0]
        let digits = trainComponent.reversed().prefix { $0.isNumber }.reversed()
        let value = String(digits)
        return value.isEmpty ? String(trainComponent) : value
    }
}

private struct ProtobufReader {
    enum Value {
        case varint(UInt64)
        case bytes(Data)
        case fixed32
        case fixed64
    }

    struct Field {
        let number: Int
        let value: Value
    }

    enum ReaderError: Error {
        case malformedData
        case unsupportedWireType(UInt64)
    }

    private let data: Data
    private var offset = 0

    init(data: Data) {
        self.data = data
    }

    mutating func nextField() throws -> Field? {
        guard offset < data.count else { return nil }
        let tag = try readVarint()
        let number = Int(tag >> 3)
        let wireType = tag & 0x07

        switch wireType {
        case 0:
            return Field(number: number, value: .varint(try readVarint()))
        case 1:
            try skip(8)
            return Field(number: number, value: .fixed64)
        case 2:
            let length = Int(try readVarint())
            guard length >= 0, offset + length <= data.count else {
                throw ReaderError.malformedData
            }
            let value = data.subdata(in: offset..<(offset + length))
            offset += length
            return Field(number: number, value: .bytes(value))
        case 5:
            try skip(4)
            return Field(number: number, value: .fixed32)
        default:
            throw ReaderError.unsupportedWireType(wireType)
        }
    }

    private mutating func readVarint() throws -> UInt64 {
        var result: UInt64 = 0
        var shift: UInt64 = 0

        while offset < data.count, shift < 64 {
            let byte = data[offset]
            offset += 1
            result |= UInt64(byte & 0x7f) << shift
            if byte & 0x80 == 0 { return result }
            shift += 7
        }
        throw ReaderError.malformedData
    }

    private mutating func skip(_ count: Int) throws {
        guard count >= 0, offset + count <= data.count else {
            throw ReaderError.malformedData
        }
        offset += count
    }
}

