//
//  BindingStoreTests.swift
//  ClaspTests
//

import ClaspDevice
import Foundation
import Testing
@testable import Clasp

/// JSON 예시는 설계 6.1과 P6a 사용자 결정 형식. 장치 프로토콜 바이트는 쓰지 않는다.
struct BindingStoreTests {
    static let example = """
    {
      "schemaVersion": 1,
      "activeDeviceId": "dev-1",
      "led": { "offColor": "000000" },
      "ui": { "pressHud": true },
      "pause": { "keepOnRelaunch": true, "paused": false },
      "devices": [
        {
          "id": "dev-1",
          "driver": "sayodevice-6x4f",
          "match": {
            "vendorId": 32905, "productId": 8,
            "manufacturer": "SayoDevice", "product": "SayoDevice 6x4F",
            "serial": null
          },
          "keys": [ { "keyId": 0, "name": "Web 내보내기" } ],
          "bindings": [
            {
              "keyId": 0,
              "app": { "bundleId": "com.adobe.LightroomClassicCC7", "name": "Lightroom Classic" },
              "action": { "type": "menu", "path": ["File", "Export with Preset", "Web 2048"] },
              "ledColor": "00E5FF"
            }
          ]
        }
      ]
    }
    """

    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "clasp-binding-test-\(UUID().uuidString)", directoryHint: .isDirectory)
            .appending(path: "config.json", directoryHint: .notDirectory)
    }

    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    private func parse(_ text: String) throws -> (ClaspConfig, [String]) {
        let tree = try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
        var issues: [String] = []
        let config = try ClaspConfig.parse(tree, issues: &issues)
        return (config, issues)
    }

    @Test func designExampleParsesAndRoundTrips() throws {
        let (config, issues) = try parse(Self.example)
        #expect(issues.isEmpty)
        #expect(config.activeDeviceId == "dev-1")
        let device = try #require(config.activeDevice)
        #expect(device.driver == "sayodevice-6x4f")
        #expect(device.match == DeviceIdentity(vendorID: 32905, productID: 8, manufacturer: "SayoDevice", product: "SayoDevice 6x4F", serial: nil))
        #expect(device.keyName(forKeyID: 0) == "Web 내보내기")
        let b = try #require(device.binding(forKeyID: 0))
        #expect(b.app == AppRef(bundleId: "com.adobe.LightroomClassicCC7", name: "Lightroom Classic"))
        #expect(b.action == .menu(path: ["File", "Export with Preset", "Web 2048"]))
        #expect(b.ledColor.hex == "00E5FF")

        // 파일 왕복
        let store = BindingStore(fileURL: tempURL())
        try store.save(config)
        let loaded = store.load()
        #expect(loaded.issues.isEmpty)
        #expect(loaded.config == config)
    }

    @Test func defaultsWhenSectionsMissing() throws {
        let (config, _) = try parse(#"{ "schemaVersion": 1 }"#)
        #expect(config.led.offColor == "000000")
        #expect(config.ui.pressHud == true)
        #expect(config.pause.keepOnRelaunch == true)
        #expect(config.pause.paused == false)
        #expect(config.activeDevice == nil)
        #expect(ClaspConfig().ui.pressHud && ClaspConfig().pause.keepOnRelaunch && !ClaspConfig().pause.paused)
    }

    @Test func missingFileGivesDefaultsWithoutIssues() {
        let result = BindingStore(fileURL: tempURL()).load()
        #expect(result.config == ClaspConfig())
        #expect(result.issues.isEmpty)
        #expect(result.canSave)
    }

    @Test func existingP3FileLoads() throws {
        // P3 ConfigStore가 만든 형식(schemaVersion, activeDeviceId, devices[0].match만)
        let p3 = """
        { "activeDeviceId" : "dev-1",
          "devices" : [ { "driver" : "sayodevice-6x4f", "id" : "dev-1",
            "match" : { "manufacturer" : "SayoDevice", "product" : "SayoDevice 6x4F", "productId" : 8, "serial" : "S-1", "vendorId" : 32905 } } ],
          "schemaVersion" : 1 }
        """
        let url = tempURL()
        try write(p3, to: url)
        let result = BindingStore(fileURL: url).load()
        #expect(result.issues.isEmpty)
        let device = try #require(result.config.activeDevice)
        #expect(device.match.serial == "S-1")
        #expect(device.bindings.isEmpty)
    }

    @Test func fourActionKindsAndNullAction() throws {
        let text = """
        { "schemaVersion": 1, "activeDeviceId": "d",
          "devices": [ { "id": "d", "driver": "x", "match": { "vendorId": 1, "productId": 2 },
            "bindings": [
              { "keyId": 0, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "action": { "type": "keystroke", "key": "b", "modifiers": ["cmd"] } },
              { "keyId": 1, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "action": { "type": "keySequence", "steps": [
                  { "key": "a", "modifiers": ["cmd"] },
                  { "key": "e", "modifiers": ["option", "cmd"], "delayMs": 200 } ] } },
              { "keyId": 2, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "action": { "type": "menu", "path": ["파일", "사전 설정으로 내보내기", "for_Instagram"] } },
              { "keyId": 3, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00", "action": null },
              { "keyId": 4, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00" }
            ] } ] }
        """
        let (config, issues) = try parse(text)
        #expect(issues.isEmpty)
        let d = try #require(config.activeDevice)
        #expect(d.binding(forKeyID: 0)?.action == .keystroke(KeyCombo(key: "b", modifiers: [.cmd])))
        #expect(d.binding(forKeyID: 1)?.action == .keySequence([
            KeyStep(combo: KeyCombo(key: "a", modifiers: [.cmd]), delayMs: nil),
            KeyStep(combo: KeyCombo(key: "e", modifiers: [.option, .cmd]), delayMs: 200),
        ]))
        #expect(d.binding(forKeyID: 2)?.action == .menu(path: ["파일", "사전 설정으로 내보내기", "for_Instagram"]))
        #expect(d.binding(forKeyID: 3)?.action == nil)
        #expect(d.binding(forKeyID: 3) != nil)
        #expect(d.binding(forKeyID: 4)?.action == nil)
        // 왕복해도 같다(수정키 순서 유지, null 동작 유지)
        #expect(try parse(String(decoding: JSONEncoder().encode(config.json), as: UTF8.self)).0 == config)
    }

    @Test func activateAppRoundTripsThroughBindingStoreWithoutParameters() throws {
        let (original, issues) = try parse(Self.example)
        var config = original
        #expect(issues.isEmpty)
        config.devices[0].bindings[0].action = .activateApp
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = BindingStore(fileURL: url)
        try store.save(config)
        let loaded = store.load()
        #expect(loaded.issues.isEmpty)
        #expect(loaded.config == config)
        #expect(loaded.config.activeDevice?.binding(forKeyID: 0)?.action?.json == .object(["type": .string("activateApp")]))
    }

    @Test func invalidBindingIsRejectedButFileSurvivesAndIsPreserved() throws {
        let text = """
        { "schemaVersion": 1, "activeDeviceId": "d",
          "devices": [ { "id": "d", "driver": "x", "match": { "vendorId": 1, "productId": 2 },
            "bindings": [
              { "keyId": 0, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "action": { "type": "keystroke", "key": "b", "modifiers": ["cmd"] } },
              { "keyId": 1, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "action": { "type": "applescript", "source": "x" } },
              { "keyId": 2, "app": { "bundleId": "a", "name": "A" } },
              { "keyId": 0, "app": { "bundleId": "b", "name": "B" }, "ledColor": "00E5FF" }
            ] } ] }
        """
        let (config, issues) = try parse(text)
        let d = try #require(config.activeDevice)
        #expect(d.bindings.map(\.keyId) == [0])
        #expect(d.rejectedBindings.count == 3)
        #expect(issues.count == 3)
        #expect(issues.contains { $0.contains("applescript") })
        // 저장해도 제외한 항목은 그대로 남는다
        let again = try parse(String(decoding: JSONEncoder().encode(config.json), as: UTF8.self)).0
        #expect(again.activeDevice?.rejectedBindings.count == 3)
    }

    @Test func unknownKeyAndModifierNamesAreRejected() {
        #expect(ActionSpec.parse(.object(["type": .string("keystroke"), "key": .string("f13")])) == .failure(.init(message: "알 수 없는 키 \"f13\"")))
        let r = ActionSpec.parse(.object(["type": .string("keystroke"), "key": .string("b"), "modifiers": .array([.string("hyper")])]))
        if case .success = r { Issue.record("수정키 hyper는 오류여야 함") }
    }

    @Test func corruptFileIsBackedUpAndDefaultsUsed() throws {
        let url = tempURL()
        try write("{ not json", to: url)
        let store = BindingStore(fileURL: url)
        let result = store.load(now: Date(timeIntervalSince1970: 0))
        #expect(result.config == ClaspConfig())
        #expect(result.canSave)
        #expect(result.issues.count == 1)
        #expect(!FileManager.default.fileExists(atPath: url.path))
        let names = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
        let backup = try #require(names.first { $0.hasPrefix("config.json.broken-") })
        #expect(try String(contentsOf: url.deletingLastPathComponent().appending(path: backup), encoding: .utf8) == "{ not json")
        #expect(result.issues[0].contains(backup))
    }

    @Test func unsupportedSchemaVersionIsBackedUpToo() throws {
        let url = tempURL()
        try write(#"{ "schemaVersion": 2, "devices": [] }"#, to: url)
        let result = BindingStore(fileURL: url).load()
        #expect(result.config == ClaspConfig())
        #expect(result.issues.count == 1)
        let names = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
        #expect(names.contains { $0.hasPrefix("config.json.unsupported-") })
    }

    @Test func atomicSaveUsesSiblingTempFileAndLeavesNoTrace() throws {
        let url = tempURL()
        let store = BindingStore(fileURL: url)
        let temp = store.temporaryURL()
        #expect(temp.deletingLastPathComponent() == url.deletingLastPathComponent())
        #expect(temp != store.temporaryURL())
        #expect(temp.lastPathComponent.hasPrefix(".config.json.tmp-"))

        try store.save(ClaspConfig())
        var config = store.load().config
        config.pause.paused = true
        try store.save(config)  // 기존 파일 교체
        #expect(store.load().config.pause.paused)
        let names = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
        #expect(names == ["config.json"])
    }

    @Test func failedSaveKeepsOriginalAndRemovesTemp() throws {
        let url = tempURL()
        let store = BindingStore(fileURL: url)
        try store.save(ClaspConfig())
        let original = try Data(contentsOf: url)
        // 폴더를 읽기 전용으로 만들어 임시 파일 생성을 실패시킨다.
        let dir = url.deletingLastPathComponent()
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: dir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path) }
        var config = ClaspConfig()
        config.pause.paused = true
        #expect(throws: (any Error).self) { try store.save(config) }
        #expect(try Data(contentsOf: url) == original)
    }

    // MARK: ledEffect (D14, 6.1)

    @Test func ledEffectRoundTrips() throws {
        let text = """
        { "schemaVersion": 1, "activeDeviceId": "d",
          "devices": [ { "id": "d", "driver": "x", "match": { "vendorId": 1, "productId": 2 },
            "bindings": [
              { "keyId": 0, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "futureBinding": "keep",
                "ledEffect": { "type": "blink", "speed": "custom", "onMs": 400, "offMs": 800, "futureEffect": [true] } },
              { "keyId": 1, "app": { "bundleId": "b", "name": "B" }, "ledColor": "00FF00",
                "ledEffect": { "type": "pressFlash", "shape": "breathingOnce", "trigger": "pressFadeIn", "speed": "slow" } }
            ] } ] }
        """
        let (config, issues) = try parse(text)
        #expect(issues.isEmpty)
        let d = try #require(config.activeDevice)
        #expect(d.binding(forKeyID: 0)?.ledEffect == .blink(speed: .custom, onMs: 400, offMs: 800))
        #expect(d.binding(forKeyID: 1)?.ledEffect == .pressFlash(shape: .breathingOnce, trigger: .pressFadeIn, speed: .slow, onMs: nil))
        #expect(d.binding(forKeyID: 0)?.extra["futureBinding"] == .string("keep"))
        #expect(d.binding(forKeyID: 0)?.ledEffectExtra["futureEffect"] == .array([.bool(true)]))
        // 왕복해도 같다(ms는 custom일 때만 저장)
        #expect(try parse(String(decoding: JSONEncoder().encode(config.json), as: UTF8.self)).0 == config)
    }

    @Test func ledEffectMissingIsSteadyAndNullIsReported() throws {
        let text = """
        { "schemaVersion": 1, "activeDeviceId": "d",
          "devices": [ { "id": "d", "driver": "x", "match": { "vendorId": 1, "productId": 2 },
            "bindings": [
              { "keyId": 0, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00" },
              { "keyId": 1, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00", "ledEffect": null }
            ] } ] }
        """
        let (config, issues) = try parse(text)
        #expect(issues.count == 1)
        #expect(issues.first?.contains("ledEffect") == true)
        let d = try #require(config.activeDevice)
        #expect(d.binding(forKeyID: 0)?.ledEffect == .steady)
        #expect(d.binding(forKeyID: 1)?.ledEffect == .steady)
    }

    @Test func ledEffectSubfieldDefaultsFollowDesign() {
        // { "type": "pressFlash" }만: shape blinkOnce, trigger pressLightUp, speed normal(설계 "기본")
        #expect(LEDEffect.parse(.object(["type": .string("pressFlash")]))
            == .success(.pressFlash(shape: .blinkOnce, trigger: .pressLightUp, speed: .normal, onMs: nil)))
        // custom이 아니면 ms를 저장하지 않는다(6.1 "custom일 때만")
        let blink = LEDEffect.parse(.object([
            "type": .string("blink"), "speed": .string("fast"),
            "onMs": .number(400), "offMs": .number(400),
        ]))
        #expect(blink == .success(.blink(speed: .fast, onMs: nil, offMs: nil)))
        #expect(LEDEffect.parse(.object(["type": .string("blink")]))
            == .success(.blink(speed: .normal, onMs: nil, offMs: nil)))
    }

    @Test func ledEffectUnknownValuesFallBackToSteadyWithIssue() throws {
        let text = """
        { "schemaVersion": 1, "activeDeviceId": "d",
          "devices": [ { "id": "d", "driver": "x", "match": { "vendorId": 1, "productId": 2 },
            "bindings": [
              { "keyId": 0, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "ledEffect": { "type": "pulse" } },
              { "keyId": 1, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "ledEffect": { "type": "blink", "speed": "sometimes" } },
              { "keyId": 2, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "ledEffect": { "type": "pressFlash", "shape": "wave" } }
            ] } ] }
        """
        let (config, issues) = try parse(text)
        let d = try #require(config.activeDevice)
        #expect(d.bindings.map(\.keyId) == [0, 1, 2])  // 효과만 어긋나도 항목은 남긴다
        #expect(d.bindings.allSatisfy { $0.ledEffect == .steady })
        #expect(issues.count == 3)
        #expect(issues.allSatisfy { $0.contains("ledEffect") && $0.contains("steady") })
    }

    @Test func ledEffectCustomWithoutMsFallsBackToSteady() throws {
        let text = """
        { "schemaVersion": 1, "activeDeviceId": "d",
          "devices": [ { "id": "d", "driver": "x", "match": { "vendorId": 1, "productId": 2 },
            "bindings": [
              { "keyId": 0, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "ledEffect": { "type": "blink", "speed": "custom", "onMs": 400 } },
              { "keyId": 1, "app": { "bundleId": "a", "name": "A" }, "ledColor": "FF9A00",
                "ledEffect": { "type": "pressFlash", "speed": "custom" } }
            ] } ] }
        """
        let (config, issues) = try parse(text)
        let d = try #require(config.activeDevice)
        #expect(d.bindings.allSatisfy { $0.ledEffect == .steady })
        #expect(issues.count == 2)
        #expect(issues.allSatisfy { $0.contains("ledEffect") })
    }

    @Test func ledEffectJsonAlwaysWritesTypeAndOnlyCustomMs() {
        #expect(LEDEffect.steady.json() == .object(["type": .string("steady")]))
        if case .object(let normal) = LEDEffect.blink(speed: .normal, onMs: nil, offMs: nil).json() {
            #expect(normal["type"]?.stringValue == "blink")
            #expect(normal["speed"]?.stringValue == "normal")
            #expect(normal["onMs"] == nil)
            #expect(normal["offMs"] == nil)
        } else { Issue.record("blink json은 객체여야 함") }
        if case .object(let custom) = LEDEffect.blink(speed: .custom, onMs: 400, offMs: 800).json() {
            #expect(custom["onMs"]?.intValue == 400)
            #expect(custom["offMs"]?.intValue == 800)
        } else { Issue.record("blink json은 객체여야 함") }
        if case .object(let flash) = LEDEffect.pressFlash(shape: .fadeIn, trigger: .pressFadeIn, speed: .custom, onMs: 400).json() {
            #expect(flash["shape"]?.stringValue == "fadeIn")
            #expect(flash["trigger"]?.stringValue == "pressFadeIn")
            #expect(flash["onMs"]?.intValue == 400)
        } else { Issue.record("pressFlash json은 객체여야 함") }
    }
}
