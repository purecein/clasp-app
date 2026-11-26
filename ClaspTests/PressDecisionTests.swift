//
//  PressDecisionTests.swift
//  ClaspTests
//

import ClaspDevice
import Foundation
import Testing
@testable import Clasp

/// Coordinator 판정(순수 함수) 6종. bundleId는 사전조사 문서의 앱.
struct PressDecisionTests {
    static let lr = "com.adobe.LightroomClassicCC7"
    static let logic = "com.apple.logic10"

    private func binding(_ bundleId: String = lr, action: ActionSpec? = .keystroke(KeyCombo(key: "b", modifiers: [.cmd]))) -> KeyBinding {
        KeyBinding(keyId: 0, app: AppRef(bundleId: bundleId, name: "Lightroom Classic"), action: action, ledColor: RGB(red: 0xff, green: 0x9a, blue: 0))
    }

    @Test func noBinding() {
        #expect(PressDecision.decide(binding: nil, runningBundleIds: [Self.lr], frontmost: FrontmostApp(bundleId: Self.lr, pid: 10)) == .noBinding)
    }

    @Test func actionUnspecifiedEvenWhenFrontmost() {
        let d = PressDecision.decide(binding: binding(action: nil), runningBundleIds: [Self.lr], frontmost: FrontmostApp(bundleId: Self.lr, pid: 10))
        #expect(d == .actionUnspecified)
    }

    @Test func appNotRunning() {
        #expect(PressDecision.decide(binding: binding(), runningBundleIds: [Self.logic], frontmost: FrontmostApp(bundleId: Self.logic, pid: 5)) == .appNotRunning)
        #expect(PressDecision.decide(binding: binding(), runningBundleIds: [], frontmost: nil) == .appNotRunning)
    }

    @Test func appNotFrontmost() {
        #expect(PressDecision.decide(binding: binding(), runningBundleIds: [Self.lr, Self.logic], frontmost: FrontmostApp(bundleId: Self.logic, pid: 5)) == .appNotFrontmost)
        #expect(PressDecision.decide(binding: binding(), runningBundleIds: [Self.lr], frontmost: nil) == .appNotFrontmost)
    }

    @Test func executeUsesFrontmostInstancePID() {
        // 같은 bundleId 여러 개여도 앞에 있는 인스턴스의 PID
        #expect(PressDecision.decide(binding: binding(), runningBundleIds: [Self.lr], frontmost: FrontmostApp(bundleId: Self.lr, pid: 777)) == .execute(pid: 777))
    }

    @Test func frontmostTargetCountsAsRunningEvenIfMonitorLags() {
        #expect(PressDecision.decide(binding: binding(), runningBundleIds: [], frontmost: FrontmostApp(bundleId: Self.lr, pid: 3)) == .execute(pid: 3))
    }

    @Test func skippedOutcomeMappingAndResultValue() throws {
        #expect(PressDecision.noBinding.skippedOutcome == .noBinding)
        #expect(PressDecision.actionUnspecified.skippedOutcome == .actionUnspecified)
        #expect(PressDecision.appNotRunning.skippedOutcome == .appNotRunning)
        #expect(PressDecision.appNotFrontmost.skippedOutcome == .appNotFrontmost)
        #expect(PressDecision.execute(pid: 1).skippedOutcome == nil)

        let device = DeviceConfig(id: "d", driver: "x", match: DeviceIdentity(vendorID: 1, productID: 2),
                                  keys: [KeyName(keyId: 0, name: "Web 내보내기")], bindings: [binding()])
        let r = PressDecision.result(keyID: 0, device: device, binding: device.bindings[0], outcome: .failed(reason: "메뉴 항목 없음"))
        #expect(r.keyName == "Web 내보내기")
        #expect(r.appName == "Lightroom Classic")
        #expect(r.actionSummary == "⌘B")
        #expect(r.ledColor?.hex == "FF9A00")
        #expect(r.outcome == .failed(reason: "메뉴 항목 없음"))
        let none = PressDecision.result(keyID: 5, device: device, binding: nil, outcome: .noBinding)
        #expect(none.keyName == nil && none.appName == nil && none.actionSummary == nil)
    }

    @Test func stepDelayDefaults() {
        let step = KeyStep(combo: KeyCombo(key: "a", modifiers: []), delayMs: nil)
        #expect(ActionSpec.delayMs(for: step, at: 0) == 0)
        #expect(ActionSpec.delayMs(for: step, at: 1) == ActionSpec.defaultStepDelayMs)
        #expect(ActionSpec.delayMs(for: KeyStep(combo: step.combo, delayMs: 50), at: 0) == 50)
    }

    @Test func actionResultMapsToOutcome() {
        #expect(PressDecision.outcome(for: .success) == .executed)
        #expect(PressDecision.outcome(for: .skippedNotFrontmost) == .appNotFrontmost)
        let f = ActionFailure(kind: .menuNotFound, message: "x", location: nil)
        #expect(PressDecision.outcome(for: .failure(f)) == .failed(reason: f.summary))
    }
}
