//
//  KeyEdit.swift
//  Clasp
//

import ClaspDevice
import Foundation

/// 설정 창의 동작 종류 선택(Q1: 동작 없음 = 미지정도 고를 수 있다).
nonisolated enum ActionKind: String, CaseIterable, Sendable {
    case none, keystroke, keySequence, menu

    var label: String {
        switch self {
        case .none: "동작 없음"
        case .keystroke: "키 조합"
        case .keySequence: "키 순서"
        case .menu: "메뉴"
        }
    }
}

/// 키 순서의 단계 1개 편집값. 지연은 입력 중인 글자를 그대로 들고 있다(빈 칸 = 기본값 규칙).
nonisolated struct StepEdit: Sendable, Equatable {
    var combo: KeyCombo?
    var delayText: String = ""

    /// 빈 칸이면 nil(기본값), 0~maxStepDelayMs 정수면 그 값. 그 밖이면 nil과 함께 invalid.
    var delay: (value: Int?, valid: Bool) {
        let t = delayText.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return (nil, true) }
        guard let ms = Int(t), (0...ActionSpec.maxStepDelayMs).contains(ms) else { return (nil, false) }
        return (ms, true)
    }
}

/// 동작 편집 영역의 상태. 세 종류의 편집값을 따로 들고 있어 종류를 바꿨다 돌아와도 입력이 남는다.
/// `action`은 지금 종류의 값이 완성되었을 때만 만들어진다(미완성이면 nil = 동작 미지정).
nonisolated struct ActionEditor: Sendable, Equatable {
    var kind: ActionKind = .none
    var combo: KeyCombo?
    var steps: [StepEdit] = []
    /// 메뉴 경로 단계별 제목(입력 중에는 빈 칸이 있을 수 있다)
    var menuPath: [String] = [""]

    init() {}

    init(action: ActionSpec?) {
        switch action {
        case nil: kind = .none
        case .keystroke(let c): kind = .keystroke; combo = c
        case .keySequence(let s):
            kind = .keySequence
            steps = s.map { StepEdit(combo: $0.combo, delayText: $0.delayMs.map(String.init) ?? "") }
        case .menu(let p): kind = .menu; menuPath = p
        }
    }

    var action: ActionSpec? {
        switch kind {
        case .none: return nil
        case .keystroke: return combo.map { .keystroke($0) }
        case .keySequence:
            guard !steps.isEmpty, steps.allSatisfy({ $0.combo != nil && $0.delay.valid }) else { return nil }
            return .keySequence(steps.map { KeyStep(combo: $0.combo!, delayMs: $0.delay.value) })
        case .menu:
            let path = menuPath.map { $0.trimmingCharacters(in: .whitespaces) }
            guard !path.isEmpty, !path.contains(where: \.isEmpty) else { return nil }
            return .menu(path: path)
        }
    }

    /// 저장을 막아야 하는 입력 오류(지연 값이 숫자가 아니거나 범위 밖).
    var blockingProblem: String? {
        if kind == .keySequence, steps.contains(where: { !$0.delay.valid }) {
            return "지연은 0~\(ActionSpec.maxStepDelayMs) 사이 정수(ms)여야 합니다"
        }
        return nil
    }

    /// 미완성 안내(저장은 되지만 그대로면 동작 미지정, Q1)
    var incompleteNote: String? {
        guard kind != .none, action == nil, blockingProblem == nil else { return nil }
        switch kind {
        case .keystroke: return "키 조합을 기록하세요. 비어 있으면 동작 미지정으로 저장됩니다"
        case .keySequence: return "모든 단계에 키 조합을 기록하세요. 미완성이면 동작 미지정으로 저장됩니다"
        case .menu: return "메뉴 경로의 모든 단계를 채우세요. 미완성이면 동작 미지정으로 저장됩니다"
        case .none: return nil
        }
    }
}

/// 설정 창 우측의 키 하나 편집값(D9 이름, 대상 앱, LED 색, 동작). 바인딩은 앱을 고르면 생긴다.
nonisolated struct KeyEdit: Sendable, Equatable {
    var keyId: Int
    var name: String
    var app: AppRef?
    /// HEX 입력 글자(# 허용)
    var colorText: String
    var action: ActionEditor

    init(keyId: Int, device: DeviceConfig?) {
        self.keyId = keyId
        name = device?.keyName(forKeyID: keyId) ?? ""
        let binding = device?.binding(forKeyID: keyId)
        app = binding?.app
        colorText = binding?.ledColor.hex ?? ""
        action = ActionEditor(action: binding?.action)
    }

    /// Q2(8.2, 키 하나 편집에도 적용: 사용자 결정): 동작이 있는 키의 대상 앱을 다른 bundleId로 바꾸면 동작이 지워진다(확인 필요).
    func appChangeClearsAction(to bundleId: String) -> Bool {
        guard let app, app.bundleId != bundleId else { return false }
        return action.action != nil
    }

    /// 앱을 바꾼다. clearAction이면 동작도 지운다(동작 미지정, 입력값도 비움).
    mutating func replaceApp(_ ref: AppRef, clearAction: Bool) {
        app = ref
        if clearAction { action = ActionEditor() }
    }

    var colorValue: RGB? { HexColor.parse(colorText) }

    /// Q1: 대상 앱은 있는데 동작이 지정되지 않음(동작 탭 이름 옆 주황 점). 바인딩이 없는 빈 키는 해당 없음.
    var actionUnspecified: Bool { app != nil && action.action == nil }

    /// 저장을 막는 입력 오류. 바인딩이 있을 때만 색을 검사한다.
    var blockingProblem: String? {
        if app != nil, colorValue == nil { return "LED 색은 6자리 HEX(예: 00E5FF)여야 합니다" }
        return app == nil ? nil : action.blockingProblem
    }
}
