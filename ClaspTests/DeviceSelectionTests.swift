//
//  DeviceSelectionTests.swift
//  ClaspTests
//

import ClaspDevice
import Testing
@testable import Clasp

/// 식별 정보는 기호적 값(VID 1, PID 2 등)이다. 장치 프로토콜 바이트는 쓰지 않는다.
struct DeviceSelectionTests {
    private let driver = "drv"
    private func identity(vid: Int = 1, pid: Int = 2, product: String? = "ProdX", serial: String? = nil) -> DeviceIdentity {
        DeviceIdentity(vendorID: vid, productID: pid, manufacturer: "MfrX", product: product, serial: serial)
    }

    private func config(_ devices: [DeviceConfig], active: String?) -> ClaspConfig {
        var c = ClaspConfig()
        c.devices = devices
        c.activeDeviceId = active
        return c
    }

    @Test func findsExistingBySerialWhenStored() {
        let a = DeviceConfig(id: "dev-1", driver: driver, match: identity(serial: "S1"))
        let c = config([a], active: "dev-1")
        #expect(DeviceSelection.existingDevice(in: c, matching: identity(serial: "S1"))?.id == "dev-1")
        #expect(DeviceSelection.existingDevice(in: c, matching: identity(serial: "S2")) == nil)
        #expect(DeviceSelection.existingDevice(in: c, matching: identity(serial: nil)) == nil)
    }

    @Test func findsExistingByProductWhenNoSerialStored() {
        let a = DeviceConfig(id: "dev-1", driver: driver, match: identity(serial: nil))
        let c = config([a], active: nil)
        #expect(DeviceSelection.existingDevice(in: c, matching: identity(serial: nil))?.id == "dev-1")
        #expect(DeviceSelection.existingDevice(in: c, matching: identity(product: "Other"))  == nil)
        #expect(DeviceSelection.existingDevice(in: c, matching: identity(pid: 3)) == nil)
    }

    @Test func newIDIsSmallestUnusedDevN() {
        #expect(DeviceSelection.newDeviceID(existing: []) == "dev-1")
        #expect(DeviceSelection.newDeviceID(existing: ["dev-1"]) == "dev-2")
        #expect(DeviceSelection.newDeviceID(existing: ["dev-1", "dev-3"]) == "dev-2")
        #expect(DeviceSelection.newDeviceID(existing: ["x", "dev-2"]) == "dev-1")
    }

    @Test func sameActiveDeviceIsUnchanged() {
        let a = DeviceConfig(id: "dev-1", driver: driver, match: identity(serial: "S1"))
        let c = config([a], active: "dev-1")
        #expect(DeviceSelection.plan(config: c, identity: identity(serial: "S1"), driver: driver) == .unchanged)
    }

    @Test func noActiveDeviceCreatesEmptyEntry() {
        let new = identity(vid: 7, pid: 8, product: "Pad", serial: nil)
        guard case .switchTo(let next, let id, let created) = DeviceSelection.plan(config: config([], active: nil), identity: new, driver: driver) else {
            Issue.record("전환 계획이 아님"); return
        }
        #expect(created)
        #expect(id == "dev-1")
        #expect(next.activeDeviceId == "dev-1")
        #expect(next.devices.count == 1)
        #expect(next.devices[0].driver == driver)
        #expect(next.devices[0].match == new)
        #expect(next.devices[0].keys.isEmpty && next.devices[0].bindings.isEmpty)
    }

    @Test func otherDeviceAddsEntryAndKeepsExisting() {
        let a = DeviceConfig(id: "dev-1", driver: driver, match: identity(serial: "S1"))
        let c = config([a], active: "dev-1")
        guard case .switchTo(let next, let id, let created) = DeviceSelection.plan(config: c, identity: identity(vid: 7, serial: "S9"), driver: driver) else {
            Issue.record("전환 계획이 아님"); return
        }
        #expect(created && id == "dev-2")
        #expect(next.activeDeviceId == "dev-2")
        #expect(next.devices.map(\.id) == ["dev-1", "dev-2"])
        #expect(next.devices[0] == a)
    }

    @Test func switchingToKnownDeviceReusesItWithoutChangingIt() {
        let keys = [KeyName(keyId: 3, name: "이름")]
        let a = DeviceConfig(id: "dev-1", driver: driver, match: identity(serial: "S1"), keys: keys)
        let b = DeviceConfig(id: "dev-2", driver: driver, match: identity(vid: 7, serial: "S9"))
        let c = config([a, b], active: "dev-2")
        guard case .switchTo(let next, let id, let created) = DeviceSelection.plan(config: c, identity: identity(serial: "S1"), driver: driver) else {
            Issue.record("전환 계획이 아님"); return
        }
        #expect(!created && id == "dev-1")
        #expect(next.activeDeviceId == "dev-1")
        #expect(next.devices == [a, b])
    }
}
