//
//  KeystrokePlanTests.swift
//  ClaspTests
//

import CoreGraphics
import Testing
@testable import Clasp

/// 장치 바이트 데이터는 쓰지 않는다. 가상 키코드는 kVK_ANSI_*/kVK_Command 등 시스템 상수.
struct KeystrokePlanTests {
    @Test func cmdBOrder() throws {
        let plan = try KeystrokePlanner.plan(KeyCombo(key: "b", modifiers: [.cmd]))
        let cmd = CGEventFlags.maskCommand.rawValue
        #expect(plan == [
            PlannedKeyEvent(keyCode: 55, keyDown: true, flags: cmd, isModifierKey: true),
            PlannedKeyEvent(keyCode: 11, keyDown: true, flags: cmd, isModifierKey: false),
            PlannedKeyEvent(keyCode: 11, keyDown: false, flags: cmd, isModifierKey: false),
            PlannedKeyEvent(keyCode: 55, keyDown: false, flags: 0, isModifierKey: true),
        ])
    }

    @Test func multipleModifiersAccumulateAndReleaseInReverse() throws {
        // 입력 순서와 무관하게 ⌘ ⌥ ⇧ ⌃ 순
        let plan = try KeystrokePlanner.plan(KeyCombo(key: "E", modifiers: [.shift, .cmd, .option]))
        let cmd = CGEventFlags.maskCommand.rawValue
        let opt = CGEventFlags.maskAlternate.rawValue
        let shift = CGEventFlags.maskShift.rawValue
        #expect(plan.map(\.keyCode) == [55, 58, 56, 14, 14, 56, 58, 55])
        #expect(plan.map(\.keyDown) == [true, true, true, true, false, false, false, false])
        #expect(plan.map(\.flags) == [cmd, cmd | opt, cmd | opt | shift, cmd | opt | shift, cmd | opt | shift,
                                      cmd | opt, cmd, 0])
    }

    @Test func noModifiers() throws {
        let plan = try KeystrokePlanner.plan(KeyCombo(key: "7", modifiers: []))
        #expect(plan.count == 2)
        #expect(plan.allSatisfy { $0.flags == 0 && !$0.isModifierKey })
    }

    @Test func duplicateModifiersCollapse() throws {
        let plan = try KeystrokePlanner.plan(KeyCombo(key: "a", modifiers: [.cmd, .cmd]))
        #expect(plan.count == 4)
    }

    @Test func unknownKeyThrows() {
        #expect(throws: KeystrokePlanError.unknownKey("f13")) {
            try KeystrokePlanner.plan(KeyCombo(key: "f13", modifiers: []))
        }
    }

    @Test func modifierAliases() {
        #expect(KeyModifier(name: "Command") == .cmd)
        #expect(KeyModifier(name: "alt") == .option)
        #expect(KeyModifier(name: "ctrl") == .control)
        #expect(KeyModifier(name: "fn") == nil)
    }
}
