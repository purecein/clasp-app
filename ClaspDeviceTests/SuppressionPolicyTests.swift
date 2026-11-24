//
//  SuppressionPolicyTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

/// 값은 장치 바이트가 아니라 기호적 정수다(사전 확인 데이터 규칙과 무관).
struct SuppressionPolicyTests {
    // A 장치 100 / A 이벤트 서비스 110, B 장치 200 / B 이벤트 서비스 210, 220
    private let ids = KeypadRegistryIDs(
        a: InterfaceIDs(device: 100, eventServices: [110]),
        b: InterfaceIDs(device: 200, eventServices: [210, 220])
    )

    @Test func zeroSenderPasses() {
        let v = SuppressionPolicy.evaluate(senderID: 0, ids: ids)
        #expect(v == SuppressionVerdict(drop: false, matchA: .none, matchB: .none))
    }

    @Test func missingIOHIDEventPasses() {
        #expect(SuppressionPolicy.evaluate(senderID: nil, ids: ids).drop == false)
    }

    @Test func mismatchPasses() {
        let v = SuppressionPolicy.evaluate(senderID: 999, ids: ids)
        #expect(v == SuppressionVerdict(drop: false, matchA: .none, matchB: .none))
    }

    @Test func interfaceAEventServiceDrops() {
        let v = SuppressionPolicy.evaluate(senderID: 110, ids: ids)
        #expect(v == SuppressionVerdict(drop: true, matchA: .eventService, matchB: .none))
    }

    @Test func interfaceBEventServiceDrops() {
        #expect(SuppressionPolicy.evaluate(senderID: 220, ids: ids)
                == SuppressionVerdict(drop: true, matchA: .none, matchB: .eventService))
    }

    @Test func deviceIDMatchStillDrops() {
        #expect(SuppressionPolicy.evaluate(senderID: 100, ids: ids)
                == SuppressionVerdict(drop: true, matchA: .device, matchB: .none))
        #expect(SuppressionPolicy.evaluate(senderID: 200, ids: ids)
                == SuppressionVerdict(drop: true, matchA: .none, matchB: .device))
    }

    @Test func noIDsPassesEverything() {
        #expect(SuppressionPolicy.evaluate(senderID: 110, ids: KeypadRegistryIDs()).drop == false)
    }

    @Test func deviceWithoutEventServicesYet() {
        let early = KeypadRegistryIDs(a: InterfaceIDs(device: 100), b: InterfaceIDs())
        #expect(SuppressionPolicy.evaluate(senderID: 110, ids: early).drop == false)
        #expect(SuppressionPolicy.evaluate(senderID: 100, ids: early).drop)
    }

    @Test func storeTracksAddRemoveAndEventServices() {
        let store = KeypadIDStore()
        store.add(deviceKey: 1, interface: .a, registryID: 100)
        store.add(deviceKey: 2, interface: .b, registryID: 200)
        #expect(store.setEventServices(deviceKey: 1, [110]))
        #expect(store.setEventServices(deviceKey: 1, [110]) == false)
        #expect(store.setEventServices(deviceKey: 2, [210, 220]))
        #expect(store.ids == ids)
        #expect(store.remove(deviceKey: 1)?.1 == 100)
        #expect(store.ids.a.isEmpty)
        #expect(store.remove(deviceKey: 1) == nil)
    }
}
