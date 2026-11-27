//
//  KeystrokePlan.swift
//  Clasp
//

import Carbon.HIToolbox
import CoreGraphics

/// 수정키. 이벤트 순서와 플래그 누적은 이 순서(⌘ ⌥ ⇧ ⌃)를 따른다.
nonisolated enum KeyModifier: String, CaseIterable, Sendable {
    case cmd, option, shift, control

    /// 설정 파일에서 받는 이름(별칭 포함). 모르는 이름은 nil.
    init?(name: String) {
        switch name.lowercased() {
        case "cmd", "command": self = .cmd
        case "opt", "option", "alt": self = .option
        case "shift": self = .shift
        case "ctrl", "control": self = .control
        default: return nil
        }
    }

    /// 왼쪽 수정키의 가상 키코드.
    var keyCode: UInt16 {
        switch self {
        case .cmd: UInt16(kVK_Command)
        case .option: UInt16(kVK_Option)
        case .shift: UInt16(kVK_Shift)
        case .control: UInt16(kVK_Control)
        }
    }

    var flag: CGEventFlags {
        switch self {
        case .cmd: .maskCommand
        case .option: .maskAlternate
        case .shift: .maskShift
        case .control: .maskControl
        }
    }
}

/// 키 조합 1개(예: ⌘B).
nonisolated struct KeyCombo: Sendable, Equatable {
    var key: String
    var modifiers: [KeyModifier]
}

/// 이벤트 1개의 계획(CGEvent를 만들기 전의 순수 값).
nonisolated struct PlannedKeyEvent: Sendable, Equatable {
    var keyCode: UInt16
    var keyDown: Bool
    /// 이 이벤트에 넣을 누적 플래그(CGEventFlags.rawValue).
    var flags: UInt64
    /// 수정키 자체의 이벤트면 true(flagsChanged로 보낸다).
    var isModifierKey: Bool
}

nonisolated enum KeystrokePlanError: Error, Equatable {
    case unknownKey(String)
}

nonisolated enum KeystrokePlanner {
    /// 순서: 수정키 다운(⌘ ⌥ ⇧ ⌃ 순, 누적 플래그) -> 주 키 다운(전체 플래그) -> 주 키 업(전체 플래그)
    /// -> 수정키 업(역순, 떼는 만큼 플래그 감소).
    static func plan(_ combo: KeyCombo) throws(KeystrokePlanError) -> [PlannedKeyEvent] {
        guard let keyCode = KeyCodeTable.keyCode(for: combo.key) else {
            throw .unknownKey(combo.key)
        }
        let mods = KeyModifier.allCases.filter { combo.modifiers.contains($0) }
        var events: [PlannedKeyEvent] = []
        var flags: UInt64 = 0
        for m in mods {
            flags |= m.flag.rawValue
            events.append(PlannedKeyEvent(keyCode: m.keyCode, keyDown: true, flags: flags, isModifierKey: true))
        }
        events.append(PlannedKeyEvent(keyCode: keyCode, keyDown: true, flags: flags, isModifierKey: false))
        events.append(PlannedKeyEvent(keyCode: keyCode, keyDown: false, flags: flags, isModifierKey: false))
        for m in mods.reversed() {
            flags &= ~m.flag.rawValue
            events.append(PlannedKeyEvent(keyCode: m.keyCode, keyDown: false, flags: flags, isModifierKey: true))
        }
        return events
    }
}

/// 키 이름 -> 가상 키코드(kVK_ANSI_*). P1b 시험 범위인 영문자와 숫자만.
/// kVK_ANSI_*는 자판 위치 기준이라 QWERTY 외 배열에서 같은 글자가 나오는지는 [미확인].
nonisolated enum KeyCodeTable {
    static func keyCode(for name: String) -> UInt16? {
        table[name.lowercased()]
    }

    /// 가상 키코드 -> 키 이름(키 조합 기록용). 표에 없는 키는 nil.
    static func name(forKeyCode code: UInt16) -> String? {
        reverse[code]
    }

    private static let reverse: [UInt16: String] = Dictionary(uniqueKeysWithValues: table.map { ($0.value, $0.key) })

    private static let table: [String: UInt16] = [
        "a": UInt16(kVK_ANSI_A), "b": UInt16(kVK_ANSI_B), "c": UInt16(kVK_ANSI_C),
        "d": UInt16(kVK_ANSI_D), "e": UInt16(kVK_ANSI_E), "f": UInt16(kVK_ANSI_F),
        "g": UInt16(kVK_ANSI_G), "h": UInt16(kVK_ANSI_H), "i": UInt16(kVK_ANSI_I),
        "j": UInt16(kVK_ANSI_J), "k": UInt16(kVK_ANSI_K), "l": UInt16(kVK_ANSI_L),
        "m": UInt16(kVK_ANSI_M), "n": UInt16(kVK_ANSI_N), "o": UInt16(kVK_ANSI_O),
        "p": UInt16(kVK_ANSI_P), "q": UInt16(kVK_ANSI_Q), "r": UInt16(kVK_ANSI_R),
        "s": UInt16(kVK_ANSI_S), "t": UInt16(kVK_ANSI_T), "u": UInt16(kVK_ANSI_U),
        "v": UInt16(kVK_ANSI_V), "w": UInt16(kVK_ANSI_W), "x": UInt16(kVK_ANSI_X),
        "y": UInt16(kVK_ANSI_Y), "z": UInt16(kVK_ANSI_Z),
        "0": UInt16(kVK_ANSI_0), "1": UInt16(kVK_ANSI_1), "2": UInt16(kVK_ANSI_2),
        "3": UInt16(kVK_ANSI_3), "4": UInt16(kVK_ANSI_4), "5": UInt16(kVK_ANSI_5),
        "6": UInt16(kVK_ANSI_6), "7": UInt16(kVK_ANSI_7), "8": UInt16(kVK_ANSI_8),
        "9": UInt16(kVK_ANSI_9),
    ]
}
