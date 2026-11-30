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
        #expect(t[0] == LEDState(color: red))
        #expect(t[1] == LEDState(color: blue))
    }

    /// 바인딩에 효과(D14)가 있으면 목표도 (색, 효과)다(P7g).
    @Test func runningAppUsesBindingEffect() {
        let b = [LEDBinding(keyID: 0, bundleId: "a", color: red,
                            effect: .blink(speed: .fast, onMs: nil, offMs: nil), hasAction: true)]
        let t = LEDPolicy.target(bindings: b, running: ["a"], keyCount: 4)
        #expect(t[0] == LEDState(color: red,
                                 effect: DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 25, offTime: 25)))
        #expect(t[1] == .off)
    }

    @Test func notRunningIsOff() {
        let t = LEDPolicy.target(bindings: bindings, running: [], keyCount: 24)
        #expect(t.values.allSatisfy { $0 == .off })
    }

    @Test func appOpeningKeyUsesSteadyRegardlessOfRunningAndIsOffWhenUninstalled() {
        var b = bindings
        b[0].opensApp = true
        b[0].effect = .blink(speed: .fast, onMs: nil, offMs: nil)
        let stopped = LEDPolicy.target(bindings: b, running: [], keyCount: 4)
        let running = LEDPolicy.target(bindings: b, running: ["a"], keyCount: 4)
        #expect(stopped[0] == LEDState(color: red, effect: .steady))
        #expect(running[0] == stopped[0])
        #expect(LEDPolicy.changedKeys(target: stopped, current: running) == [1])
        #expect(LEDPolicy.changedKeys(target: stopped, current: [:]) == Array(0..<4))
        let uninstalled = LEDPolicy.target(bindings: b, running: [], keyCount: 4, uninstalled: ["a"])
        #expect(uninstalled[0] == .off)
    }

    @Test func noActionIsOffEvenIfRunning() {
        let t = LEDPolicy.target(bindings: bindings, running: ["a", "b"], keyCount: 24)
        #expect(t[2] == .off)
        #expect(t[3] == LEDState(color: blue))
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
        var current: [Int: LEDState] = target
        current[1] = .off
        #expect(LEDPolicy.changedKeys(target: target, current: current) == [1])
    }

    /// 비교는 색+효과(P7f): 색이 같아도 효과가 다르면 바뀐 것으로 본다. 목표는 색+steady(`.steady`).
    @Test func changedKeysComparesEffectNotJustColor() {
        let key = 0
        let color = red
        let blink = DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 100, offTime: 100)
        let target: [Int: LEDState] = [key: LEDState(color: color)]
        // 색+steady가 같으면 바뀐 것 아님. steady 목표는 `.steady`.
        #expect(LEDPolicy.changedKeys(target: target, current: [key: LEDState(color: color, effect: .steady)]) == [])
        #expect(LEDPolicy.changedKeys(target: target, current: [key: LEDState(color: color)]) == [])
        // 색이 같아도 효과가 다르면 바뀐 것으로.
        // steady→blink
        #expect(LEDPolicy.changedKeys(target: target, current: [key: LEDState(color: color, effect: blink)]) == [key])
        // trigger≠0
        #expect(LEDPolicy.changedKeys(target: target, current: [key: LEDState(color: color, effect: DeviceLEDEffect(lightMode: 0, trigger: 1))]) == [key])
        // on 시간 다름
        #expect(LEDPolicy.changedKeys(target: target, current: [key: LEDState(color: color, effect: DeviceLEDEffect(lightMode: 0, trigger: 0, onTime: 50, offTime: nil))]) == [key])
        // off 시간 다름
        #expect(LEDPolicy.changedKeys(target: target, current: [key: LEDState(color: color, effect: DeviceLEDEffect(lightMode: 0, trigger: 0, onTime: nil, offTime: 50))]) == [key])
        // [23] 모드(Light Mode) 다름
        #expect(LEDPolicy.changedKeys(target: target, current: [key: LEDState(color: color, effect: DeviceLEDEffect(lightMode: 1, trigger: 0))]) == [key])
        // 색도 다르고 효과도 다르면 당연히 바뀐 것으로.
        #expect(LEDPolicy.changedKeys(target: target, current: [key: LEDState(color: blue, effect: blink)]) == [key])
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
        let among = LEDPolicy.keysAffectedByRunningChange(["b"], bindings: bindings)
        #expect(among == [3])
        #expect(LEDPolicy.changedKeys(target: target, current: [:], among: among) == [3])
    }

    @Test func keysBoundToIncludesNoActionKeys() {
        #expect(LEDPolicy.keysAffectedByRunningChange(["a"], bindings: bindings) == [0, 1, 2])
        #expect(LEDPolicy.keysAffectedByRunningChange(["zzz"], bindings: bindings).isEmpty)
    }

    @Test func runningChangeScopeExcludesAppOpeningKeysEvenWithoutCurrentDeviceState() {
        var b = bindings
        b[0].opensApp = true
        let among = LEDPolicy.keysAffectedByRunningChange(["a"], bindings: b)
        let target = LEDPolicy.target(bindings: b, running: ["a"], keyCount: 4)
        #expect(among == [1, 2])
        #expect(LEDPolicy.changedKeys(target: target, current: [:], among: among) == [1, 2])
    }

    @Test func noBindingsMeansAllOff() {
        let t = LEDPolicy.target(bindings: [], running: ["a", "b"], keyCount: 24)
        #expect(t.count == 24)
        #expect(t.values.allSatisfy { $0 == .off })
    }
}
