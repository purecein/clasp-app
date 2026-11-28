//
//  BindingStore.swift
//  Clasp
//

import ClaspDevice
import Foundation
import OSLog

// 설정 파일(설계 6.1). 위치: ~/Library/Application Support/Clasp/config.json
// P3 ConfigStore(최소 저장소)와 P5 TemporaryBindings를 대체한다.
//
// 읽기 방식: JSON을 트리(JSONValue)로 읽고 6.1 스키마의 모델로 옮긴다. Codable 자동 합성을 쓰지 않는 이유는
// "모르는 동작 type, 빠진 ledColor 같은 항목 하나의 오류로 파일 전체를 버리지 않기" 위해서다.
//  - 바인딩·키·장치 항목이 잘못되면 그 항목만 `rejected*`에 원본 그대로 보관하고(저장 때 되살려 사용자의 내용을 지우지 않는다)
//    동작·LED 계산에서는 제외하고 issues로 알린다.
//  - 모르는 필드(root, 장치, 키, 바인딩 수준)는 extra에 보관해 저장 때 되살린다.
// 파일 전체를 쓸 수 없는 경우(JSON 파싱 실패, schemaVersion 지원 안 함)는 파일을 백업하고 기본값으로 시작한다.

/// 알 수 없는 필드를 보존하기 위한 JSON 트리.
nonisolated enum JSONValue: Codable, Equatable, Sendable {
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
    var boolValue: Bool? { if case .bool(let v) = self { v } else { nil } }
}

// MARK: - 모델 (6.1 필드 이름 그대로)

nonisolated struct AppRef: Sendable, Equatable {
    var bundleId: String
    var name: String
}

nonisolated struct KeyName: Sendable, Equatable {
    var keyId: Int
    var name: String
    var extra: [String: JSONValue] = [:]
}

nonisolated struct KeyBinding: Sendable, Equatable {
    var keyId: Int
    var app: AppRef
    /// nil = 동작 미지정(Q1)
    var action: ActionSpec?
    /// 필수(D5)
    var ledColor: RGB
    /// LED 효과(D14, 6.1). 필드 없으면 켜짐 유지(steady)로 읽는다.
    var ledEffect: LEDEffect = .steady
    var extra: [String: JSONValue] = [:]

    var ledBinding: LEDBinding {
        LEDBinding(keyID: keyId, bundleId: app.bundleId, color: ledColor, effect: ledEffect, hasAction: action != nil)
    }
}

/// 읽지 못해 제외한 항목(원본과 이유).
nonisolated struct RejectedEntry: Sendable, Equatable {
    var raw: JSONValue
    var reason: String
}

nonisolated struct DeviceConfig: Sendable, Equatable {
    var id: String
    var driver: String
    var match: DeviceIdentity
    var keys: [KeyName] = []
    var bindings: [KeyBinding] = []
    var rejectedKeys: [RejectedEntry] = []
    var rejectedBindings: [RejectedEntry] = []
    var extra: [String: JSONValue] = [:]

    func binding(forKeyID keyId: Int) -> KeyBinding? { bindings.first { $0.keyId == keyId } }
    func keyName(forKeyID keyId: Int) -> String? { keys.first { $0.keyId == keyId }?.name }
}

nonisolated struct LEDSettings: Sendable, Equatable {
    /// 소등 색. 지금은 모델에만 있고, 소등 값은 D5대로 000000으로 쓴다(이 값을 쓰는 곳은 설정 화면이 생길 때 정한다).
    var offColor = "000000"
}

nonisolated struct UISettings: Sendable, Equatable {
    var pressHud = true
}

nonisolated struct PauseSettings: Sendable, Equatable {
    var keepOnRelaunch = true
    var paused = false
}

nonisolated struct ClaspConfig: Sendable, Equatable {
    static let supportedSchemaVersion = 1

    var schemaVersion = ClaspConfig.supportedSchemaVersion
    var activeDeviceId: String?
    var led = LEDSettings()
    var ui = UISettings()
    var pause = PauseSettings()
    var devices: [DeviceConfig] = []
    var rejectedDevices: [RejectedEntry] = []
    var extra: [String: JSONValue] = [:]

    var activeDevice: DeviceConfig? {
        guard let id = activeDeviceId else { return nil }
        return devices.first { $0.id == id }
    }
}

// MARK: - JSON 변환

nonisolated enum ConfigParseError: Error, Equatable {
    case notAnObject
    case unsupportedSchema(String)
}

nonisolated extension ClaspConfig {
    /// JSON 트리 → 모델. 항목별 오류는 issues에 모으고 그 항목만 제외한다.
    static func parse(_ value: JSONValue, issues: inout [String]) throws(ConfigParseError) -> ClaspConfig {
        guard case .object(var root) = value else { throw .notAnObject }
        guard let version = root["schemaVersion"]?.intValue else {
            throw .unsupportedSchema("schemaVersion이 없거나 정수가 아님")
        }
        guard version == supportedSchemaVersion else {
            throw .unsupportedSchema("schemaVersion \(version)은 지원하지 않음(지원: \(supportedSchemaVersion))")
        }
        root["schemaVersion"] = nil

        var config = ClaspConfig()
        config.activeDeviceId = take(&root, "activeDeviceId")?.stringValue

        if case .object(let o)? = take(&root, "led") {
            if let c = o["offColor"]?.stringValue {
                if RGB(hex: c) != nil { config.led.offColor = c } else { issues.append("led.offColor \"\(c)\"는 RRGGBB 형식이 아님: 기본값 사용") }
            }
        }
        if case .object(let o)? = take(&root, "ui") {
            if let b = o["pressHud"]?.boolValue { config.ui.pressHud = b }
        }
        if case .object(let o)? = take(&root, "pause") {
            if let b = o["keepOnRelaunch"]?.boolValue { config.pause.keepOnRelaunch = b }
            if let b = o["paused"]?.boolValue { config.pause.paused = b }
        }

        if case .array(let entries)? = take(&root, "devices") {
            for (index, entry) in entries.enumerated() {
                switch DeviceConfig.parse(entry, issues: &issues, label: "devices[\(index)]") {
                case .success(let d):
                    if config.devices.contains(where: { $0.id == d.id }) {
                        let reason = "장치 id \"\(d.id)\"가 중복됨"
                        issues.append("devices[\(index)]: \(reason)(제외)")
                        config.rejectedDevices.append(RejectedEntry(raw: entry, reason: reason))
                    } else {
                        config.devices.append(d)
                    }
                case .failure(let failure):
                    let reason = failure.reason
                    issues.append("devices[\(index)]: \(reason)(제외)")
                    config.rejectedDevices.append(RejectedEntry(raw: entry, reason: reason))
                }
            }
        }
        config.extra = root
        return config
    }

    /// 모델 → JSON 트리(저장용). 제외했던 항목과 모르는 필드를 되살린다.
    var json: JSONValue {
        var root = extra
        root["schemaVersion"] = .number(Double(schemaVersion))
        if let activeDeviceId { root["activeDeviceId"] = .string(activeDeviceId) }
        root["led"] = .object(["offColor": .string(led.offColor)])
        root["ui"] = .object(["pressHud": .bool(ui.pressHud)])
        root["pause"] = .object(["keepOnRelaunch": .bool(pause.keepOnRelaunch), "paused": .bool(pause.paused)])
        root["devices"] = .array(devices.map(\.json) + rejectedDevices.map(\.raw))
        return .object(root)
    }
}

private nonisolated func take(_ dict: inout [String: JSONValue], _ key: String) -> JSONValue? {
    dict.removeValue(forKey: key)
}

nonisolated extension DeviceConfig {
    static func parse(_ value: JSONValue, issues: inout [String], label: String) -> Result<DeviceConfig, ConfigEntryError> {
        guard case .object(var obj) = value else { return .failure(.init("객체가 아님")) }
        guard let id = take(&obj, "id")?.stringValue, !id.isEmpty else { return .failure(.init("id 없음")) }
        guard let driver = take(&obj, "driver")?.stringValue else { return .failure(.init("driver 없음")) }
        guard case .object(let m)? = take(&obj, "match"),
              let vendor = m["vendorId"]?.intValue, let product = m["productId"]?.intValue
        else { return .failure(.init("match.vendorId/productId 없음")) }
        var device = DeviceConfig(id: id, driver: driver, match: DeviceIdentity(
            vendorID: vendor, productID: product,
            manufacturer: m["manufacturer"]?.stringValue, product: m["product"]?.stringValue,
            serial: m["serial"]?.stringValue))

        if case .array(let entries)? = take(&obj, "keys") {
            for (index, entry) in entries.enumerated() {
                if case .object(var o) = entry, let keyId = take(&o, "keyId")?.intValue, let name = take(&o, "name")?.stringValue,
                   !device.keys.contains(where: { $0.keyId == keyId }) {
                    device.keys.append(KeyName(keyId: keyId, name: name, extra: o))
                } else {
                    let reason = "keyId/name이 없거나 중복"
                    issues.append("\(label).keys[\(index)]: \(reason)(제외)")
                    device.rejectedKeys.append(RejectedEntry(raw: entry, reason: reason))
                }
            }
        }
        if case .array(let entries)? = take(&obj, "bindings") {
            for (index, entry) in entries.enumerated() {
                switch KeyBinding.parse(entry, issues: &issues, label: "\(label).bindings[\(index)]") {
                case .success(let b):
                    if device.bindings.contains(where: { $0.keyId == b.keyId }) {
                        let reason = "keyId \(b.keyId)의 바인딩이 중복됨(키 1개 = 앱 1개 + 동작 1개)"
                        issues.append("\(label).bindings[\(index)]: \(reason)(제외)")
                        device.rejectedBindings.append(RejectedEntry(raw: entry, reason: reason))
                    } else {
                        device.bindings.append(b)
                    }
                case .failure(let failure):
                    let reason = failure.reason
                    issues.append("\(label).bindings[\(index)]: \(reason)(제외)")
                    device.rejectedBindings.append(RejectedEntry(raw: entry, reason: reason))
                }
            }
        }
        device.extra = obj
        return .success(device)
    }

    var json: JSONValue {
        var obj = extra
        obj["id"] = .string(id)
        obj["driver"] = .string(driver)
        obj["match"] = .object([
            "vendorId": .number(Double(match.vendorID)),
            "productId": .number(Double(match.productID)),
            "manufacturer": match.manufacturer.map(JSONValue.string) ?? .null,
            "product": match.product.map(JSONValue.string) ?? .null,
            "serial": match.serial.map(JSONValue.string) ?? .null,
        ])
        obj["keys"] = .array(keys.map { k in
            var o = k.extra
            o["keyId"] = .number(Double(k.keyId))
            o["name"] = .string(k.name)
            return .object(o)
        } + rejectedKeys.map(\.raw))
        obj["bindings"] = .array(bindings.map(\.json) + rejectedBindings.map(\.raw))
        return .object(obj)
    }
}

nonisolated extension KeyBinding {
    /// `issues`에 항목 단위 알림(ledEffect 알 수 없음 등)을 남긴다. `label`은 알림 앞의 위치(예: `devices[0].bindings[1]`).
    static func parse(_ value: JSONValue, issues: inout [String], label: String) -> Result<KeyBinding, ConfigEntryError> {
        guard case .object(var obj) = value else { return .failure(.init("객체가 아님")) }
        guard let keyId = take(&obj, "keyId")?.intValue, (0..<24).contains(keyId) else { return .failure(.init("keyId가 없거나 0~23 밖")) }
        guard case .object(let a)? = take(&obj, "app"), let bundleId = a["bundleId"]?.stringValue, !bundleId.isEmpty else {
            return .failure(.init("app.bundleId 없음"))
        }
        let appName = a["name"]?.stringValue ?? bundleId
        guard let hex = take(&obj, "ledColor")?.stringValue, let color = RGB(hex: hex) else {
            return .failure(.init("ledColor가 없거나 RRGGBB 형식이 아님"))
        }
        var action: ActionSpec?
        switch take(&obj, "action") {
        case nil, .some(.null):
            action = nil  // 동작 미지정(Q1)
        case .some(let v):
            switch ActionSpec.parse(v) {
            case .success(let spec): action = spec
            case .failure(let e): return .failure(.init(e.message))
            }
        }
        // ledEffect(D14, 6.1): 없거나 null이면 켜짐 유지. 알 수 없거나 형식이 어긋나면 steady로 읽고 알림만 남긴다(항목 제외 안 함).
        var effect: LEDEffect = .steady
        switch take(&obj, "ledEffect") {
        case nil, .some(.null):
            break
        case .some(let v):
            switch LEDEffect.parse(v) {
            case .success(let e): effect = e
            case .failure(let why): issues.append("\(label): ledEffect \(why.reason) — steady로 읽음")
            }
        }
        return .success(KeyBinding(keyId: keyId, app: AppRef(bundleId: bundleId, name: appName), action: action, ledColor: color, ledEffect: effect, extra: obj))
    }

    var json: JSONValue {
        var obj = extra
        obj["keyId"] = .number(Double(keyId))
        obj["app"] = .object(["bundleId": .string(app.bundleId), "name": .string(app.name)])
        obj["action"] = action?.json ?? .null
        obj["ledColor"] = .string(ledColor.hex)
        obj["ledEffect"] = ledEffect.json
        return .object(obj)
    }
}

// MARK: - ledEffect (D14, 6.1)

nonisolated extension LEDEffect {
    /// 6.1 `ledEffect` 객체 파싱. 실패 이유는 issues에 남긴다(항목은 steady로 유지).
    /// - steady: `{ "type": "steady" }`
    /// - blink: `{ "type": "blink", "speed": ..., "onMs": ..., "offMs": ... }` — onMs·offMs는 custom일 때만(없으면 실패)
    /// - pressFlash: `{ "type": "pressFlash", "shape": ..., "trigger": ..., "speed": ..., "onMs": ... }` — onMs는 custom일 때만.
    ///   fadeIn·fadeOut은 speed를 무시하지만(패치 시 [25] 미사용) 값 자체는 저장된다.
    /// - 하위 필드 기본값(설계 "기본"): speed normal, shape blinkOnce, trigger pressLightUp.
    static func parse(_ value: JSONValue) -> Result<LEDEffect, ConfigEntryError> {
        do { return .success(try parseThrowing(value)) }
        catch let error as ConfigEntryError { return .failure(error) }
        catch { return .failure(.init("알 수 없는 오류")) }
    }

    private static func parseThrowing(_ value: JSONValue) throws -> LEDEffect {
        guard case .object(let o) = value else { throw ConfigEntryError("객체가 아님") }
        switch o["type"]?.stringValue {
        case nil:
            throw ConfigEntryError("type 없음")
        case "steady":
            return .steady
        case "blink":
            let speed = try parseSpeed(o)
            let onMs = try parseMs(o, "onMs")
            let offMs = try parseMs(o, "offMs")
            if speed == .custom, onMs == nil || offMs == nil {
                throw ConfigEntryError("custom speed에는 onMs와 offMs가 필요함")
            }
            // onMs·offMs는 custom일 때만 의미가 있어 그 외에는 저장하지 않는다(6.1)
            return .blink(speed: speed, onMs: speed == .custom ? onMs : nil, offMs: speed == .custom ? offMs : nil)
        case "pressFlash":
            let shape = try parseShape(o)
            let trigger = try parseTrigger(o)
            let speed = try parseSpeed(o)
            let onMs = try parseMs(o, "onMs")
            if speed == .custom, onMs == nil {
                throw ConfigEntryError("custom speed에는 onMs가 필요함")
            }
            return .pressFlash(shape: shape, trigger: trigger, speed: speed, onMs: speed == .custom ? onMs : nil)
        case let type?:
            throw ConfigEntryError("type \"\(type)\" 알 수 없음(steady/blink/pressFlash)")
        }
    }

    private static func parseSpeed(_ o: [String: JSONValue]) throws -> LEDEffectSpeed {
        switch o["speed"]?.stringValue {
        case nil: return .normal  // 기본 보통
        case "fast": return .fast
        case "normal": return .normal
        case "slow": return .slow
        case "custom": return .custom
        case let s?: throw ConfigEntryError("speed \"\(s)\" 알 수 없음(fast/normal/slow/custom)")
        }
    }

    private static func parseShape(_ o: [String: JSONValue]) throws -> LEDEffectShape {
        switch o["shape"]?.stringValue {
        case nil: return .blinkOnce  // 기본 한 번 깜박
        case "blinkOnce": return .blinkOnce
        case "breathingOnce": return .breathingOnce
        case "fadeIn": return .fadeIn
        case "fadeOut": return .fadeOut
        case let s?: throw ConfigEntryError("shape \"\(s)\" 알 수 없음(blinkOnce/breathingOnce/fadeIn/fadeOut)")
        }
    }

    private static func parseTrigger(_ o: [String: JSONValue]) throws -> LEDEffectTrigger {
        switch o["trigger"]?.stringValue {
        case nil: return .pressLightUp  // 기본 바로
        case "pressLightUp": return .pressLightUp
        case "pressFadeIn": return .pressFadeIn
        case let s?: throw ConfigEntryError("trigger \"\(s)\" 알 수 없음(pressLightUp/pressFadeIn)")
        }
    }

    /// custom ms(정수). 필드 없으면 nil.
    private static func parseMs(_ o: [String: JSONValue], _ key: String) throws -> Int? {
        guard let v = o[key] else { return nil }
        guard let value = v.intValue else { throw ConfigEntryError("\(key)가 정수가 아님") }
        return value
    }

    /// 6.1 `ledEffect` 쓰기(저장용). onMs·offMs는 custom일 때만 쓴다.
    var json: JSONValue {
        switch self {
        case .steady:
            return .object(["type": .string("steady")])
        case .blink(let speed, let onMs, let offMs):
            var o: [String: JSONValue] = ["type": .string("blink"), "speed": .string(speed.rawValue)]
            if speed == .custom {
                o["onMs"] = .number(Double(onMs ?? 400))
                o["offMs"] = .number(Double(offMs ?? 400))
            }
            return .object(o)
        case .pressFlash(let shape, let trigger, let speed, let onMs):
            var o: [String: JSONValue] = [
                "type": .string("pressFlash"),
                "shape": .string(shape.rawValue),
                "trigger": .string(trigger.rawValue),
                "speed": .string(speed.rawValue),
            ]
            if speed == .custom {
                o["onMs"] = .number(Double(onMs ?? 400))
            }
            return .object(o)
        }
    }
}

// MARK: - 저장소

nonisolated struct ConfigLoadResult: Sendable {
    var config: ClaspConfig
    /// 메뉴·로그에 알릴 내용(손상 백업, 제외한 항목 등)
    var issues: [String]
    /// false면 저장하지 않는다(파일을 읽을 수 없거나 백업하지 못해 원본을 지킬 수 없음)
    var canSave: Bool
}

nonisolated struct BindingStore: Sendable {
    let fileURL: URL

    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "Clasp", directoryHint: .isDirectory)
            .appending(path: "config.json", directoryHint: .notDirectory)
    }

    init(fileURL: URL = BindingStore.defaultURL) {
        self.fileURL = fileURL
    }

    /// 읽기. 파일이 없으면 기본값(이슈 없음).
    /// 파싱 실패·지원하지 않는 schemaVersion: 원본을 `config.json.broken-<날짜>`/`.unsupported-<날짜>`로 옮겨 백업하고 기본값으로 시작.
    /// 지원하지 않는 schemaVersion도 같은 방식인 이유: 더 새 버전이 쓴 파일일 수 있어 그대로 덮어쓰면 내용을 잃으므로 백업이 필요하고,
    /// 기존 버전이 해석할 수 없는 파일로 동작할 수도 없다.
    func load(now: Date = .now) -> ConfigLoadResult {
        let fm = FileManager.default
        guard fm.fileExists(atPath: fileURL.path) else {
            return ConfigLoadResult(config: ClaspConfig(), issues: [], canSave: true)
        }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            let message = "설정 파일을 읽지 못함(덮어쓰지 않음): \(error.localizedDescription)"
            return ConfigLoadResult(config: ClaspConfig(), issues: [message], canSave: false)
        }
        let tree: JSONValue
        do {
            tree = try JSONDecoder().decode(JSONValue.self, from: data)
        } catch {
            return backUpAndReset(suffix: "broken", reason: "JSON 파싱 실패", now: now)
        }
        var issues: [String] = []
        do {
            let config = try ClaspConfig.parse(tree, issues: &issues)
            return ConfigLoadResult(config: config, issues: issues, canSave: true)
        } catch {
            switch error {
            case .notAnObject: return backUpAndReset(suffix: "broken", reason: "최상위가 객체가 아님", now: now)
            case .unsupportedSchema(let why): return backUpAndReset(suffix: "unsupported", reason: why, now: now)
            }
        }
    }

    private func backUpAndReset(suffix: String, reason: String, now: Date) -> ConfigLoadResult {
        let backup = backupURL(suffix: suffix, now: now)
        do {
            try FileManager.default.moveItem(at: fileURL, to: backup)
            return ConfigLoadResult(
                config: ClaspConfig(),
                issues: ["설정 파일을 읽을 수 없음(\(reason)): \(backup.lastPathComponent)로 백업하고 기본값으로 시작"],
                canSave: true)
        } catch {
            return ConfigLoadResult(
                config: ClaspConfig(),
                issues: ["설정 파일을 읽을 수 없음(\(reason)), 백업도 실패(덮어쓰지 않음): \(error.localizedDescription)"],
                canSave: false)
        }
    }

    func backupURL(suffix: String, now: Date) -> URL {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        let base = fileURL.lastPathComponent + ".\(suffix)-" + f.string(from: now)
        let dir = fileURL.deletingLastPathComponent()
        var candidate = dir.appending(path: base, directoryHint: .notDirectory)
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = dir.appending(path: "\(base)-\(n)", directoryHint: .notDirectory)
            n += 1
        }
        return candidate
    }

    /// 같은 폴더의 임시 파일 경로(같은 볼륨이어야 교체가 원자적이다).
    func temporaryURL() -> URL {
        fileURL.deletingLastPathComponent()
            .appending(path: ".\(fileURL.lastPathComponent).tmp-\(UUID().uuidString)", directoryHint: .notDirectory)
    }

    /// 원자적 저장: 임시 파일에 다 쓴 뒤 교체한다. 쓰는 도중 실패해도 원본은 그대로이고 임시 파일은 지운다.
    func save(_ config: ClaspConfig) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(config.json)
        let temp = temporaryURL()
        do {
            try data.write(to: temp)
            if fm.fileExists(atPath: fileURL.path) {
                _ = try fm.replaceItemAt(fileURL, withItemAt: temp)
            } else {
                try fm.moveItem(at: temp, to: fileURL)
            }
        } catch {
            try? fm.removeItem(at: temp)
            throw error
        }
    }
}

/// 설정 항목 하나를 읽지 못한 이유.
nonisolated struct ConfigEntryError: Error, Sendable, Equatable {
    var reason: String
    init(_ reason: String) { self.reason = reason }
}
