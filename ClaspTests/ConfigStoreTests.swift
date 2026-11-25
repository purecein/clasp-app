//
//  ConfigStoreTests.swift
//  ClaspTests
//

import ClaspDevice
import Foundation
import Testing
@testable import Clasp

/// 장치 프로토콜 바이트는 쓰지 않는다. JSON 예시는 설계 6.1.
struct ConfigStoreTests {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "clasp-config-test-\(UUID().uuidString)", directoryHint: .isDirectory)
            .appending(path: "config.json", directoryHint: .notDirectory)
    }

    @Test func missingFileLoadsEmptyConfig() throws {
        let config = try ConfigStore(fileURL: tempURL()).load()
        #expect(config.activeDevice == nil)
        #expect(config.devices.isEmpty)
    }

    @Test func setActiveWritesIdDriverAndMatchWithNullSerial() throws {
        let store = ConfigStore(fileURL: tempURL())
        var config = ConfigFile()
        config.setActive(StoredDevice(id: "dev-1", driver: "sayodevice-6x4f",
                                      match: DeviceIdentity(vendorID: 32905, productID: 8, manufacturer: "SayoDevice", product: "SayoDevice 6x4F")))
        try store.save(config)
        let text = try String(contentsOf: store.fileURL, encoding: .utf8)
        #expect(text.contains("\"serial\" : null"))
        #expect(text.contains("\"vendorId\" : 32905"))
        let loaded = try store.load()
        #expect(loaded.activeDeviceId == "dev-1")
        #expect(loaded.activeDevice?.driver == "sayodevice-6x4f")
        #expect(loaded.activeDevice?.match == DeviceIdentity(vendorID: 32905, productID: 8, manufacturer: "SayoDevice", product: "SayoDevice 6x4F", serial: nil))
    }

    @Test func unknownFieldsSurviveReadModifyWrite() throws {
        let store = ConfigStore(fileURL: tempURL())
        try FileManager.default.createDirectory(at: store.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = """
        {
          "schemaVersion": 1,
          "activeDeviceId": "dev-1",
          "led": { "offColor": "000000" },
          "ui": { "pressHud": true },
          "devices": [
            {
              "id": "dev-1",
              "driver": "sayodevice-6x4f",
              "match": { "vendorId": 32905, "productId": 8, "manufacturer": "SayoDevice", "product": "SayoDevice 6x4F", "serial": null },
              "keys": [ { "keyId": 0, "name": "Web" } ],
              "bindings": [ { "keyId": 0, "ledColor": "00E5FF" } ]
            }
          ]
        }
        """
        try original.write(to: store.fileURL, atomically: true, encoding: .utf8)
        var config = try store.load()
        #expect(config.activeDevice?.match.serial == nil)
        config.setActive(StoredDevice(id: "dev-1", driver: "sayodevice-6x4f",
                                      match: DeviceIdentity(vendorID: 32905, productID: 8, manufacturer: "SayoDevice", product: "SayoDevice 6x4F", serial: "S1")))
        try store.save(config)

        let reloaded = try store.load()
        #expect(reloaded.activeDevice?.match.serial == "S1")
        // 모르는 필드가 그대로다.
        #expect(reloaded.root["led"] == .object(["offColor": .string("000000")]))
        #expect(reloaded.root["ui"] == .object(["pressHud": .bool(true)]))
        guard case .array(let devices) = reloaded.root["devices"], case .object(let device) = devices[0] else {
            Issue.record("devices 형식")
            return
        }
        #expect(devices.count == 1)
        #expect(device["keys"] != nil)
        #expect(device["bindings"] != nil)
    }

    @Test func setActiveAddsSecondDeviceWithoutDroppingFirst() {
        var config = ConfigFile()
        config.setActive(StoredDevice(id: "dev-1", driver: "d", match: DeviceIdentity(vendorID: 1, productID: 2, product: "A")))
        config.setActive(StoredDevice(id: "dev-2", driver: "d", match: DeviceIdentity(vendorID: 3, productID: 4, product: "B")))
        #expect(config.devices.map(\.id) == ["dev-1", "dev-2"])
        #expect(config.activeDeviceId == "dev-2")
    }

    @Test func corruptFileThrowsInsteadOfBeingTreatedAsEmpty() throws {
        let store = ConfigStore(fileURL: tempURL())
        try FileManager.default.createDirectory(at: store.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "{ not json".write(to: store.fileURL, atomically: true, encoding: .utf8)
        #expect(throws: (any Error).self) { try store.load() }
    }
}
