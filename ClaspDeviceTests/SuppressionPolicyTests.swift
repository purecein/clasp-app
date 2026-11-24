//
//  SuppressionPolicyTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

/// 값은 장치 바이트가 아니라 기호적 정수다(사전 확인 데이터 규칙과 무관).
struct SuppressionPolicyTests {
    private let ids = KeypadRegistryIDs(a: 100, b: 200)

    @Test func zeroSenderPasses() {
        let v = SuppressionPolicy.evaluate(senderID: 0, ids: ids)
        #expect(v == SuppressionVerdict(drop: false, matchesA: false, matchesB: false))
    }

    @Test func missingIOHIDEventPasses() {
        #expect(SuppressionPolicy.evaluate(senderID: nil, ids: ids).drop == false)
    }

    @Test func mismatchPasses() {
        let v = SuppressionPolicy.evaluate(senderID: 999, ids: ids)
        #expect(v == SuppressionVerdict(drop: false, matchesA: false, matchesB: false))
    }

    @Test func interfaceAMatchDrops() {
        let v = SuppressionPolicy.evaluate(senderID: 100, ids: ids)
        #expect(v == SuppressionVerdict(drop: true, matchesA: true, matchesB: false))
    }

    @Test func interfaceBMatchDrops() {
        let v = SuppressionPolicy.evaluate(senderID: 200, ids: ids)
        #expect(v == SuppressionVerdict(drop: true, matchesA: false, matchesB: true))
    }

    @Test func noDeviceIDsPassesEverything() {
        #expect(SuppressionPolicy.evaluate(senderID: 100, ids: KeypadRegistryIDs()).drop == false)
    }

    @Test func onlyOneInterfacePresent() {
        let onlyB = KeypadRegistryIDs(a: nil, b: 200)
        #expect(SuppressionPolicy.evaluate(senderID: 200, ids: onlyB).drop)
        #expect(SuppressionPolicy.evaluate(senderID: 100, ids: onlyB).drop == false)
    }

    @Test func storeTracksAddAndRemove() {
        let store = KeypadIDStore()
        store.add(deviceKey: 1, interface: .a, registryID: 100)
        store.add(deviceKey: 2, interface: .b, registryID: 200)
        #expect(store.ids == ids)
        #expect(store.remove(deviceKey: 1)?.1 == 100)
        #expect(store.ids == KeypadRegistryIDs(a: nil, b: 200))
        #expect(store.remove(deviceKey: 1) == nil)
    }
}
