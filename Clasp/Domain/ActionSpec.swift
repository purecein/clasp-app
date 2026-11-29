//
//  ActionSpec.swift
//  Clasp
//

import Foundation

/// keySequence의 단계 1개. delayMs는 그 단계 앞의 대기(밀리초). nil이면 기본값 규칙(`ActionSpec.defaultStepDelayMs`).
nonisolated struct KeyStep: Sendable, Equatable {
    var combo: KeyCombo
    var delayMs: Int?
}

/// 바인딩의 동작(설계 5.3 중 기본 범위). JSON 형식은 사용자 결정(progress.md P6a):
/// - keystroke: `{"type":"keystroke","key":"b","modifiers":["cmd"]}`
/// - keySequence: `{"type":"keySequence","steps":[{"key":"a","modifiers":["cmd"]},{"key":"e","modifiers":["option","cmd"],"delayMs":200}]}`
/// - menu: `{"type":"menu","path":["File","Export with Preset","Web 2048"]}`
/// - activateApp: `{"type":"activateApp"}`
nonisolated enum ActionSpec: Sendable, Equatable {
    case keystroke(KeyCombo)
    case keySequence([KeyStep])
    case menu(path: [String])
    case activateApp

    /// 단계 앞 대기의 기본값. 첫 단계는 앞에 보낸 것이 없어 delayMs를 적지 않으면 대기하지 않는다.
    /// 근거: 사전 확인에 측정값이 없다. 사용자 결정 예시(200)에 맞춘 개발 중 값이며
    /// 실제 앱(Logic Pro, Lightroom Classic)에서 단계 사이에 모자라면 delayMs로 늘린다 [미확인].
    static let defaultStepDelayMs = 200
    static let maxStepDelayMs = 10_000

    /// 단계 앞 대기 시간(밀리초). 첫 단계(index 0)는 지정이 없으면 0.
    static func delayMs(for step: KeyStep, at index: Int) -> Int {
        step.delayMs ?? (index == 0 ? 0 : defaultStepDelayMs)
    }

    /// 키 누름 표시·로그용 요약.
    var summary: String {
        switch self {
        case .keystroke(let c): Self.comboText(c)
        case .keySequence(let steps): "키 순서 " + steps.map { Self.comboText($0.combo) }.joined(separator: " → ")
        case .menu(let path): "메뉴 " + path.joined(separator: " › ")
        case .activateApp: "앱 열기"
        }
    }

    static func comboText(_ c: KeyCombo) -> String {
        let order: [(KeyModifier, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.cmd, "⌘")]
        let mods = order.filter { c.modifiers.contains($0.0) }.map(\.1).joined()
        return mods + c.key.uppercased()
    }
}

nonisolated struct ActionParseError: Error, Sendable, Equatable {
    var message: String
}

nonisolated extension ActionSpec {
    /// JSON 트리에서 동작을 읽는다. null은 호출하는 쪽에서 "동작 미지정"으로 처리한다.
    /// 모르는 type, 빠진 필드, 알 수 없는 키·수정키 이름은 오류로 돌려준다(파일 전체를 버리지 않는다: 호출하는 쪽이 그 바인딩만 제외).
    static func parse(_ value: JSONValue) -> Result<ActionSpec, ActionParseError> {
        guard case .object(let obj) = value else { return .failure(.init(message: "action이 객체가 아님")) }
        guard let type = obj["type"]?.stringValue else { return .failure(.init(message: "action.type 없음")) }
        switch type {
        case "keystroke":
            return parseCombo(obj).map { .keystroke($0) }
        case "keySequence":
            guard case .array(let items) = obj["steps"], !items.isEmpty else {
                return .failure(.init(message: "keySequence.steps가 비었거나 없음"))
            }
            var steps: [KeyStep] = []
            for (index, item) in items.enumerated() {
                guard case .object(let o) = item else { return .failure(.init(message: "steps[\(index)]가 객체가 아님")) }
                switch parseCombo(o) {
                case .failure(let e): return .failure(.init(message: "steps[\(index)]: \(e.message)"))
                case .success(let combo):
                    var delay: Int?
                    if let d = o["delayMs"], d != .null {
                        guard let ms = d.intValue, (0...maxStepDelayMs).contains(ms) else {
                            return .failure(.init(message: "steps[\(index)].delayMs는 0~\(maxStepDelayMs) 정수여야 함"))
                        }
                        delay = ms
                    }
                    steps.append(KeyStep(combo: combo, delayMs: delay))
                }
            }
            return .success(.keySequence(steps))
        case "menu":
            guard case .array(let items) = obj["path"], !items.isEmpty else {
                return .failure(.init(message: "menu.path가 비었거나 없음"))
            }
            let path = items.compactMap(\.stringValue)
            guard path.count == items.count, !path.contains(where: \.isEmpty) else {
                return .failure(.init(message: "menu.path는 비지 않은 문자열 배열이어야 함"))
            }
            return .success(.menu(path: path))
        case "activateApp":
            return .success(.activateApp)
        default:
            return .failure(.init(message: "알 수 없는 동작 종류 \"\(type)\""))
        }
    }

    private static func parseCombo(_ obj: [String: JSONValue]) -> Result<KeyCombo, ActionParseError> {
        guard let key = obj["key"]?.stringValue, !key.isEmpty else { return .failure(.init(message: "key 없음")) }
        guard KeyCodeTable.keyCode(for: key) != nil else { return .failure(.init(message: "알 수 없는 키 \"\(key)\"")) }
        var mods: [KeyModifier] = []
        switch obj["modifiers"] {
        case nil, .some(.null): break
        case .some(.array(let names)):
            for n in names {
                guard let name = n.stringValue, let m = KeyModifier(name: name) else {
                    return .failure(.init(message: "알 수 없는 수정키 \(n)"))
                }
                if !mods.contains(m) { mods.append(m) }
            }
        default:
            return .failure(.init(message: "modifiers가 배열이 아님"))
        }
        return .success(KeyCombo(key: key, modifiers: mods))
    }

    /// JSON 트리로 만든다(저장용).
    var json: JSONValue {
        switch self {
        case .keystroke(let c):
            var o = Self.comboJSON(c)
            o["type"] = .string("keystroke")
            return .object(o)
        case .keySequence(let steps):
            let items: [JSONValue] = steps.map { step in
                var o = Self.comboJSON(step.combo)
                if let d = step.delayMs { o["delayMs"] = .number(Double(d)) }
                return .object(o)
            }
            return .object(["type": .string("keySequence"), "steps": .array(items)])
        case .menu(let path):
            return .object(["type": .string("menu"), "path": .array(path.map(JSONValue.string))])
        case .activateApp:
            return .object(["type": .string("activateApp")])
        }
    }

    private static func comboJSON(_ c: KeyCombo) -> [String: JSONValue] {
        ["key": .string(c.key), "modifiers": .array(c.modifiers.map { .string($0.rawValue) })]
    }
}
