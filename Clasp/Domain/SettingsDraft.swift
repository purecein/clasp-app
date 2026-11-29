//
//  SettingsDraft.swift
//  Clasp
//

import ClaspDevice
import Foundation

/// 설정 창의 편집본(설계 6.2 draft, Q4). 활성 장치의 keys·bindings 사본만 들고 있다.
/// 저장 전까지 설정 파일·키패드 동작·LED에는 영향이 없다. 저장 때는 `applied(to:)`로 현재 config 위에
/// 키 편집 범위(해당 장치의 keys/bindings)만 덮어쓴다 — ui·pause·led·다른 장치·rejected 항목·모르는 필드는 현재 값 그대로다.
nonisolated struct SettingsDraft: Sendable, Equatable {
    let deviceId: String
    private(set) var base: DeviceConfig
    private(set) var work: DeviceConfig

    init?(config: ClaspConfig) {
        guard let device = config.activeDevice else { return nil }
        deviceId = device.id
        base = device
        work = device
    }

    /// 저장하지 않은 변경이 있는가(키 이름·바인딩 목록 비교).
    var hasChanges: Bool { work.keys != base.keys || work.bindings != base.bindings }

    /// 키 이름 규칙(D9, 6.1): 앞뒤 공백을 지우고 비면 keys 항목을 지운다. 이미 있는 항목은 자리·모르는 필드를 유지한다.
    mutating func setName(_ raw: String, forKey keyId: Int) {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let index = work.keys.firstIndex { $0.keyId == keyId }
        if name.isEmpty {
            if let index { work.keys.remove(at: index) }
        } else if let index {
            work.keys[index].name = name
        } else {
            work.keys.append(KeyName(keyId: keyId, name: name))
        }
    }

    /// 편집값을 반영한다. 앱이 없으면 바인딩이 없는 키다. 색이 잘못된 입력이면 기존 색(없으면 기본값)을 쓴다(저장은 화면이 막는다).
    mutating func apply(_ edit: KeyEdit) {
        setName(edit.name, forKey: edit.keyId)
        guard let app = edit.app else {
            work.bindings.removeAll { $0.keyId == edit.keyId }
            return
        }
        let others = work.bindings.filter { $0.keyId != edit.keyId }
        let existing = work.binding(forKeyID: edit.keyId)
        let color = edit.colorValue ?? existing?.ledColor ?? LEDPalette.defaultColor(forApp: app.bundleId, existing: others)
        var binding = existing ?? KeyBinding(keyId: edit.keyId, app: app, action: nil, ledColor: color)
        binding.app = app
        binding.ledColor = color
        if !edit.opensApp, edit.effect.problem == nil { binding.ledEffect = edit.effect.effect }
        binding.action = edit.action.action
        if let i = work.bindings.firstIndex(where: { $0.keyId == edit.keyId }) {
            work.bindings[i] = binding
        } else {
            work.bindings.append(binding)
        }
    }

    /// 일괄 적용(D8, Q4: draft에만). 규칙:
    /// - 앱 지정: 바인딩이 없는 키는 새 바인딩(동작 미지정, 색 = 입력 색 또는 D5 기본 색 규칙). 다른 앱으로 바뀌는 키는
    ///   clearActions가 true일 때 동작을 지운다(Q2, 호출자가 확인을 받은 뒤). 같은 앱이면 동작·저장된 앱 이름 그대로.
    /// - 색 지정: 바인딩이 있는 키의 색만 바꾼다. 앱 없이 색만 넣을 때 바인딩이 없는 키는 건너뛴다.
    /// - 효과 지정: 앱 열기 키의 효과는 보존한다(D15). 앱을 지정하지 않으면 바인딩이 없는 키도 건너뛴다.
    /// - 지정하지 않은 항목은 키별 원래 값을 유지한다. 키 이름은 건드리지 않는다(D9).
    mutating func applyBulk(keys: [Int], input: BulkInput, clearActions: Bool) {
        for k in keys.sorted() {
            if let existing = work.binding(forKeyID: k) {
                var b = existing
                if let app = input.app {
                    if b.app.bundleId != app.bundleId {
                        if clearActions { b.action = nil }
                        b.app = app
                    }
                }
                if let color = input.color { b.ledColor = color }
                if !existing.opensApp, let effect = input.effect { b.ledEffect = effect }
                setBinding(b)
            } else if let app = input.app {
                let color = input.color ?? LEDPalette.defaultColor(forApp: app.bundleId, existing: work.bindings)
                var binding = KeyBinding(keyId: k, app: app, action: nil, ledColor: color)
                if let effect = input.effect { binding.ledEffect = effect }
                setBinding(binding)
            }
        }
    }

    private mutating func setBinding(_ binding: KeyBinding) {
        if let i = work.bindings.firstIndex(where: { $0.keyId == binding.keyId }) {
            work.bindings[i] = binding
        } else {
            work.bindings.append(binding)
        }
    }

    /// "바인딩 삭제"(D9): 바인딩만 지우고 keys 이름은 남긴다.
    mutating func deleteBinding(forKey keyId: Int) {
        work.bindings.removeAll { $0.keyId == keyId }
    }

    /// 취소: 편집본을 처음 상태로.
    mutating func revert() { work = base }

    /// 현재 config 위에 키 편집 범위만 반영한 새 config. 장치가 사라졌으면 nil.
    func applied(to config: ClaspConfig) -> ClaspConfig? {
        guard let index = config.devices.firstIndex(where: { $0.id == deviceId }) else { return nil }
        var next = config
        next.devices[index].keys = work.keys
        next.devices[index].bindings = work.bindings
        return next
    }

    /// 저장에 성공했을 때: 저장된 상태가 새 기준.
    mutating func markSaved() { base = work }
}

/// 격자 칸 1개의 표시 값(화면 설계 9절). LED 켬/끔은 설계 6.3과 같은 규칙(바인딩 있음 + 동작 있음 + 대상 앱 실행 중)으로 계산한다.
nonisolated struct CellInfo: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        case empty      // 바인딩 없음 — "비어 있음"
        case noAction   // 앱만 있고 동작 없음 — "동작 미지정", LED 끔(Q1)
        case bound      // 앱 + 동작
    }

    var keyId: Int
    var name: String?
    var kind: Kind
    var appName: String?
    var actionText: String?
    /// 설정한 LED 색(바인딩이 있을 때)
    var color: RGB?
    /// 이 동작에 적용되는 LED 효과(바인딩이 있을 때)
    var effect: LEDEffect?
    var opensApp = false
    var appRunning: Bool
    var appInstalled: Bool
    var ledOn: Bool

    static func make(keyId: Int, device: DeviceConfig, running: Set<String>, isInstalled: (String) -> Bool) -> CellInfo {
        let name = device.keyName(forKeyID: keyId)
        guard let b = device.binding(forKeyID: keyId) else {
            return CellInfo(keyId: keyId, name: name, kind: .empty, appName: nil, actionText: nil, color: nil, effect: nil,
                            appRunning: false, appInstalled: true, ledOn: false)
        }
        let isRunning = running.contains(b.app.bundleId)
        let installed = isRunning || isInstalled(b.app.bundleId)
        let led = b.ledBinding
        return CellInfo(keyId: keyId, name: name, kind: b.action == nil ? .noAction : .bound, appName: b.app.name,
                        actionText: b.action?.summary, color: b.ledColor, effect: led.effectiveEffect, opensApp: led.opensApp,
                        appRunning: isRunning, appInstalled: installed, ledOn: led.isLit(running: isRunning, installed: installed))
    }
}

/// 설정 창 안의 키 조합 기록(화면 설계 8절). KeyCodeTable이 아는 키(영문자·숫자)만 받는다.
nonisolated enum KeyComboRecorder {
    enum Result: Sendable, Equatable {
        case combo(KeyCombo)
        case unsupported
    }

    static func record(keyCode: UInt16, command: Bool, option: Bool, shift: Bool, control: Bool) -> Result {
        guard let name = KeyCodeTable.name(forKeyCode: keyCode) else { return .unsupported }
        let mods = KeyModifier.allCases.filter {
            switch $0 {
            case .cmd: command
            case .option: option
            case .shift: shift
            case .control: control
            }
        }
        return .combo(KeyCombo(key: name, modifiers: mods))
    }
}
