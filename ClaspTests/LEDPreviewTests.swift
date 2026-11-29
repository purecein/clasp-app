//
//  LEDPreviewTests.swift
//  ClaspTests
//

import ClaspDevice
import Foundation
import Testing
@testable import Clasp

/// 미리보기 상태 전이와 목표 계산의 우선(5.1). 장치 바이트는 쓰지 않는다.
struct LEDPreviewTests {
    let red = RGB(red: 1, green: 2, blue: 3)
    let blue = RGB(red: 4, green: 5, blue: 6)
    let t0 = Date(timeIntervalSince1970: 1000)

    @Test func startSetsCurrentWithUntil() {
        var s = LEDPreviewState()
        let r = s.start(keyId: 3, color: red, now: t0, duration: .seconds(3))
        #expect(r.replacedKey == nil)
        #expect(s.current?.keyId == 3)
        #expect(s.current?.color == red)
        #expect(s.current?.effect == nil)
        #expect(s.current?.until == t0.addingTimeInterval(3))
    }

    @Test func newPreviewReplacesAndReportsOldKey() {
        var s = LEDPreviewState()
        let a = s.start(keyId: 3, color: red, now: t0)
        let b = s.start(keyId: 5, color: blue, now: t0)
        #expect(b.replacedKey == 3)
        #expect(b.serial != a.serial)
        #expect(s.current?.keyId == 5)
    }

    @Test func staleTimerDoesNotEndNewPreview() {
        var s = LEDPreviewState()
        let a = s.start(keyId: 3, color: red, now: t0)
        _ = s.start(keyId: 3, color: blue, now: t0)
        #expect(s.expire(serial: a.serial) == nil)
        #expect(s.current?.color == blue)
    }

    @Test func expireEndsCurrentOnce() {
        var s = LEDPreviewState()
        let a = s.start(keyId: 3, color: red, now: t0)
        #expect(s.expire(serial: a.serial) == 3)
        #expect(s.current == nil)
        #expect(s.expire(serial: a.serial) == nil)
    }

    @Test func cancelReturnsKeyAndInvalidatesTimer() {
        var s = LEDPreviewState()
        let a = s.start(keyId: 7, color: red, now: t0)
        #expect(s.cancel() == 7)
        #expect(s.current == nil)
        #expect(s.expire(serial: a.serial) == nil)
        #expect(s.cancel() == nil)
    }

    @Test func previewOverridesTargetOnlyForItsKey() {
        let bindings = [
            LEDBinding(keyID: 0, bundleId: "a", color: red, hasAction: true),
            LEDBinding(keyID: 1, bundleId: "a", color: red, hasAction: true),
        ]
        let preview = LEDPreview(keyId: 0, color: blue, effect: nil, until: t0)
        let running = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 24, preview: preview)
        #expect(running[0] == LEDState(color: blue))
        #expect(running[1] == LEDState(color: red))
        // 앱이 꺼져도(종료 알림) 미리보기 키는 미리보기 색을 유지한다
        let quit = LEDPolicy.target(bindings: bindings, running: [], keyCount: 24, preview: preview)
        #expect(quit[0] == LEDState(color: blue))
        #expect(quit[1] == .off)
        // 바인딩 없는 키에도 켠다
        let free = LEDPolicy.target(bindings: bindings, running: [], keyCount: 24, preview: LEDPreview(keyId: 9, color: red, effect: nil, until: t0))
        #expect(free[9] == LEDState(color: red))
    }

    /// 미리보기의 효과(D14)도 (색, 효과)로 우선한다(P7g). 효과 없으면 steady.
    @Test func previewUsesItsEffect() {
        let bindings = [LEDBinding(keyID: 0, bundleId: "a", color: red, hasAction: true)]
        let preview = LEDPreview(keyId: 0, color: blue,
                                 effect: .blink(speed: .fast, onMs: nil, offMs: nil), until: t0)
        let t = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 4, preview: preview)
        #expect(t[0] == LEDState(color: blue,
                                 effect: DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 25, offTime: 25)))
        // 효과 없으면 steady
        let plain = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 4,
                                     preview: LEDPreview(keyId: 0, color: blue, effect: nil, until: t0))
        #expect(plain[0] == LEDState(color: blue))
    }

    @Test func expiryRestoresSavedColorAndEffect() {
        var state = LEDPreviewState()
        let saved = LEDEffect.pressFlash(shape: .blinkOnce, trigger: .pressLightUp, speed: .slow, onMs: nil)
        let bindings = [LEDBinding(keyID: 0, bundleId: "a", color: red, effect: saved, hasAction: true)]
        let started = state.start(keyId: 0, color: red, effect: .steady, now: t0)
        let during = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 1, preview: state.current)
        #expect(during[0] == LEDState(color: red))
        #expect(state.expire(serial: started.serial) == 0)
        let after = LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 1, preview: state.current)
        #expect(after[0] == LEDState(color: red, effect: saved.deviceEffect))
        #expect(LEDPolicy.changedKeys(target: after, current: during) == [0])
    }

    @Test func afterPreviewEndsTargetIsMomentaryState() {
        let bindings = [LEDBinding(keyID: 0, bundleId: "a", color: red, hasAction: true)]
        // 미리보기 중 앱이 실행됐다가: 끝난 시점의 목표는 그 시점 실행 상태를 따른다
        #expect(LEDPolicy.target(bindings: bindings, running: ["a"], keyCount: 24, preview: nil)[0] == LEDState(color: red))
        #expect(LEDPolicy.target(bindings: bindings, running: [], keyCount: 24, preview: nil)[0] == .off)
    }

    @Test func outOfRangePreviewKeyIgnored() {
        let t = LEDPolicy.target(bindings: [], running: [], keyCount: 24, preview: LEDPreview(keyId: 99, color: red, effect: nil, until: t0))
        #expect(t.count == 24)
        #expect(t[99] == nil)
    }

    /// 새 미리보기가 키를 바꿀 때: 같은 차례에서 앞 키는 목표(끔)로, 새 키는 미리보기 색으로 바뀐 키로 잡힌다.
    @Test func switchingKeysChangesBothKeys() {
        let preview = LEDPreview(keyId: 5, color: blue, effect: nil, until: t0)
        let target = LEDPolicy.target(bindings: [], running: [], keyCount: 24, preview: preview)
        let current: [Int: LEDState] = [3: LEDState(color: red, effect: .steady), 5: .off]  // 3번이 앞 미리보기로 켜져 있음
        #expect(LEDPolicy.changedKeys(target: target, current: current, among: [3, 5]) == [3, 5])
    }

    @Test func availability() {
        #expect(LEDPreviewPolicy.availability(deviceAttached: false, paused: false) == .deviceNotReady)
        #expect(LEDPreviewPolicy.availability(deviceAttached: false, paused: true) == .deviceNotReady)
        #expect(LEDPreviewPolicy.availability(deviceAttached: true, paused: true) == .paused)
        #expect(LEDPreviewPolicy.availability(deviceAttached: true, paused: false) == .ready)
    }
}
