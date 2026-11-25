//
//  ConfigStore.swift
//  Clasp
//

import ClaspDevice
import Foundation
import OSLog

// 설정 파일 최소 저장소(P3). 설계 6.1 중 activeDeviceId, devices[].id/driver/match만 읽고 쓴다.
// 나중에 추가될 필드(keys, bindings, led, ui, pause 등)는 JSON 트리째 보관해 읽고 쓰면서 지우지 않는다.
// 위치: ~/Library/Application Support/Clasp/config.json (6.1). BindingStore가 오면 P6에서 대체된다.

/// 알 수 없는 필드를 보존하기 위한 JSON 트리.
enum JSONValue: Codable, Equatable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }

    func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .string(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }

    var stringValue: String? { if case .string(let v) = self { v } else { nil } }
    var intValue: Int? { if case .number(let v) = self { Int(exactly: v) } else { nil } }
}

/// 선택 장치 항목(devices[] 중 P3가 아는 필드).
struct StoredDevice: Equatable, Sendable {
    var id: String
    var driver: String
    var match: DeviceIdentity
}

/// 설정 파일 내용. root에 모든 필드를 두고, P3가 아는 필드만 읽고 고친다.
struct ConfigFile: Equatable, Sendable {
    static let schemaVersion = 1
    private(set) var root: [String: JSONValue]

    init(root: [String: JSONValue] = [:]) {
        self.root = root
        if self.root["schemaVersion"] == nil { self.root["schemaVersion"] = .number(Double(Self.schemaVersion)) }
    }

    var activeDeviceId: String? { root["activeDeviceId"]?.stringValue }

    var devices: [StoredDevice] {
        guard case .array(let entries) = root["devices"] else { return [] }
        return entries.compactMap { entry in
            guard case .object(let obj) = entry,
                  let id = obj["id"]?.stringValue, let driver = obj["driver"]?.stringValue,
                  case .object(let m) = obj["match"],
                  let vendor = m["vendorId"]?.intValue, let product = m["productId"]?.intValue
            else { return nil }
            return StoredDevice(id: id, driver: driver, match: DeviceIdentity(
                vendorID: vendor, productID: product,
                manufacturer: m["manufacturer"]?.stringValue, product: m["product"]?.stringValue,
                serial: m["serial"]?.stringValue))
        }
    }

    var activeDevice: StoredDevice? {
        guard let id = activeDeviceId else { return nil }
        return devices.first { $0.id == id }
    }

    /// 장치 항목을 추가하거나(같은 id가 있으면) id/driver/match만 바꾸고 activeDeviceId로 지정한다.
    /// 기존 항목의 다른 필드(keys, bindings 등)는 그대로 둔다.
    mutating func setActive(_ device: StoredDevice) {
        let match: JSONValue = .object([
            "vendorId": .number(Double(device.match.vendorID)),
            "productId": .number(Double(device.match.productID)),
            "manufacturer": device.match.manufacturer.map(JSONValue.string) ?? .null,
            "product": device.match.product.map(JSONValue.string) ?? .null,
            "serial": device.match.serial.map(JSONValue.string) ?? .null,
        ])
        var entries: [JSONValue] = []
        if case .array(let existing) = root["devices"] { entries = existing }
        if let index = entries.firstIndex(where: { if case .object(let o) = $0 { o["id"]?.stringValue == device.id } else { false } }),
           case .object(var obj) = entries[index] {
            obj["driver"] = .string(device.driver)
            obj["match"] = match
            entries[index] = .object(obj)
        } else {
            entries.append(.object(["id": .string(device.id), "driver": .string(device.driver), "match": match]))
        }
        root["devices"] = .array(entries)
        root["activeDeviceId"] = .string(device.id)
    }
}

/// config.json 읽기·쓰기. 읽기 실패(파일 없음 제외)면 덮어쓰지 않도록 오류를 돌려준다.
struct ConfigStore: Sendable {
    let fileURL: URL

    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "Clasp", directoryHint: .isDirectory)
            .appending(path: "config.json", directoryHint: .notDirectory)
    }

    init(fileURL: URL = ConfigStore.defaultURL) {
        self.fileURL = fileURL
    }

    /// 파일이 없으면 빈 설정.
    func load() throws -> ConfigFile {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return ConfigFile() }
        let data = try Data(contentsOf: fileURL)
        let root = try JSONDecoder().decode([String: JSONValue].self, from: data)
        return ConfigFile(root: root)
    }

    func save(_ config: ConfigFile) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(config.root).write(to: fileURL, options: .atomic)
    }
}
