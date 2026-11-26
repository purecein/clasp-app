//
//  LEDPolicyTests.swift
//  ClaspTests
//

import ClaspDevice
import Testing
@testable import Clasp

/// 장치 바이트가 아닌 기호적 값(설계 6.3 규칙)만 쓴다.
struct LEDPolicyTests {
    let red = RGB(red: 1, green: 2, blue: 3)
    let blue = RGB(red: 4, green: 5, blue: 6)
    var bindings: [LEDBinding] {
        [
            LEDBinding(keyID: 0, bundleId: "a", color: red, hasAction: true),
            LEDBinding(keyID: 1, bundleId: "a", color: blue, hasAction: true),
            LEDBinding(keyID: 2, bundleId: "a", color: red, hasAction: false),  // 동작 미지정
            LEDBinding(keyID: 3, bundleId: "b", color: blue, hasAction: true),
        ]
    }

    @Test func runningAppLightsItsKeysWithBindingColor() {
        let t = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 24)
        #expect(t.count == 24)
        #expect(t[0] == red)
        #expect(t[1] == blue)
    }

    @Test func notRunningIsOff() {
        let t = LEDPolicy.target(bindings: bindings, running: [], keyCount: 24)
        #expect(t.values.allSatisfy { $0 == .off })
    }

    @Test func noActionIsOffEvenIfRunning() {
        let t = LEDPolicy.target(bindings: bindings, running: ["a", "b"], keyCount: 24)
        #expect(t[2] == .off)
        #expect(t[3] == blue)
    }

    @Test func unboundKeysAreOff() {
        let t = LEDPolicy.target(bindings: bindings, running: ["a", "b"], keyCount: 24)
        #expect(t[10] == .off)
        #expect(t[23] == .off)
    }

    @Test func outOfRangeBindingIgnored() {
        let t = LEDPolicy.target(bindings: [LEDBinding(keyID: 30, bundleId: "a", color: red, hasAction: true)], running: ["a"], keyCount: 24)
        #expect(t.count == 24)
    }

    @Test func changedKeysOnlyDifferent() {
        let target = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 4)
        var current = target
        current[1] = .off
        #expect(LEDPolicy.changedKeys(target: target, current: current) == [1])
    }

    @Test func missingStateCountsAsChanged() {
        let target = LEDPolicy.target(bindings: bindings, running: [], keyCount: 4)
        #expect(LEDPolicy.changedKeys(target: target, current: [:]) == [0, 1, 2, 3])
        #expect(LEDPolicy.changedKeys(target: target, current: [0: .off, 1: .off]) == [2, 3])
    }

    @Test func invalidatedThenFullSyncCoversAll24() {
        let target = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 24)
        #expect(LEDPolicy.changedKeys(target: target, current: [:]) == Array(0..<24))
    }

    @Test func amongLimitsToAppKeys() {
        let target = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 24)
        let among = LEDPolicy.keys(boundTo: ["b"], bindings: bindings)
        #expect(among == [3])
        #expect(LEDPolicy.changedKeys(target: target, current: [:], among: among) == [3])
    }

    @Test func keysBoundToIncludesNoActionKeys() {
        #expect(LEDPolicy.keys(boundTo: ["a"], bindings: bindings) == [0, 1, 2])
        #expect(LEDPolicy.keys(boundTo: ["zzz"], bindings: bindings).isEmpty)
    }

    @Test func temporaryBindingsLayout() {
        let t = LEDPolicy.target(bindings: TemporaryBindings.all, running: [TemporaryBindings.lightroom, TemporaryBindings.logic], keyCount: 24)
        for k in 0...3 { #expect(t[k] != .off) }
        for k in 4...7 { #expect(t[k] == .off) }
        for k in 8...11 { #expect(t[k] != .off) }
        for k in 12..<24 { #expect(t[k] == .off) }
    }
}
