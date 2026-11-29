//
//  KeyEdit.swift
//  Clasp
//

import ClaspDevice
import Foundation

/// 설정 창의 동작 종류 선택(Q1: 동작 없음 = 미지정도 고를 수 있다).
nonisolated enum ActionKind: String, CaseIterable, Sendable {
    case none, keystroke, keySequence, menu, activateApp

    var label: String {
        switch self {
        case .none: "동작 없음"
        case .keystroke: "키 조합"
        case .keySequence: "키 순서"
        case .menu: "메뉴"
        case .activateApp: ActionSpec.activateApp.summary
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

/// 동작 편집 영역의 상태. 종류별 파라미터을 따로 들고 있어 종류를 바꿨다 돌아와도 입력이 남는다.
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
        case .activateApp: kind = .activateApp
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
        case .activateApp: return .activateApp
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
        case .none, .activateApp: return nil
        }
    }
}

/// LED 효과 종류(화면 선택용, D14).
nonisolated enum LEDEffectKind: String, CaseIterable, Sendable {
    case steady
    case blink
    case pressFlash

    var label: String {
        switch self {
        case .steady: "켜짐 유지"
        case .blink: "계속 깜박임"
        case .pressFlash: "누르면 반응"
        }
    }
}

/// LED 효과 편집값(D14, 화면 3-1절). `effect`는 저장할 값, 나머지 필드는 세부 화면 입력.
/// `ActionEditor`와 같은 방식: 종류를 바꿨다 돌아와도 입력이 남는다.
nonisolated struct LEDEffectEdit: Sendable, Equatable {
    var kind: LEDEffectKind = .steady
    var blinkSpeed: LEDEffectSpeed = .normal
    var blinkOnMs: String = ""    // 직접 입력(ms). custom일 때만 쓴다
    var blinkOffMs: String = ""
    var flashShape: LEDEffectShape = .blinkOnce
    var flashTrigger: LEDEffectTrigger = .pressLightUp
    var flashSpeed: LEDEffectSpeed = .normal
    var flashOnMs: String = ""

    init() {}

    /// 저장된 값에서 편집 화면으로(역매핑). custom이면 ms를 문자로, 프리셋이면 빈 문자.
    init(effect: LEDEffect) {
        switch effect {
        case .steady:
            kind = .steady
        case .blink(let speed, let onMs, let offMs):
            kind = .blink
            blinkSpeed = speed
            blinkOnMs = speed == .custom ? onMs.map(String.init) ?? "" : ""
            blinkOffMs = speed == .custom ? offMs.map(String.init) ?? "" : ""
        case .pressFlash(let shape, let trigger, let speed, let onMs):
            kind = .pressFlash
            flashShape = shape
            flashTrigger = trigger
            flashSpeed = speed
            flashOnMs = speed == .custom ? onMs.map(String.init) ?? "" : ""
        }
    }

    /// 저장·미리보기에 쓸 값. 유효하지 않은 입력은 호출자가 `problem`으로 검사한다.
    var effect: LEDEffect {
        switch kind {
        case .steady:
            return .steady
        case .blink:
            if blinkSpeed == .custom {
                guard let on = Self.durationMs(blinkOnMs), let off = Self.durationMs(blinkOffMs) else {
                    return .blink(speed: .normal, onMs: nil, offMs: nil)
                }
                return .blink(speed: .custom, onMs: on, offMs: off)
            }
            return .blink(speed: blinkSpeed, onMs: nil, offMs: nil)
        case .pressFlash:
            if flashSpeed == .custom {
                guard let on = Self.durationMs(flashOnMs) else {
                    return .pressFlash(shape: flashShape, trigger: flashTrigger, speed: .normal, onMs: nil)
                }
                return .pressFlash(shape: flashShape, trigger: flashTrigger, speed: .custom, onMs: on)
            }
            return .pressFlash(shape: flashShape, trigger: flashTrigger, speed: flashSpeed, onMs: nil)
        }
    }

    /// 저장을 막아야 하는 입력 오류: custom인데 ms가 비어 있거나 정수가 아니면.
    var problem: String? {
        switch kind {
        case .steady:
            return nil
        case .blink:
            guard blinkSpeed == .custom else { return nil }
            if Self.durationMs(blinkOnMs) == nil { return "켜짐 시간은 정수(ms)여야 합니다" }
            if Self.durationMs(blinkOffMs) == nil { return "꺼짐 시간은 정수(ms)여야 합니다" }
            return nil
        case .pressFlash:
            guard flashShape.usesOnTime, flashSpeed == .custom else { return nil }
            return Self.durationMs(flashOnMs) == nil ? "켜짐 시간은 정수(ms)여야 합니다" : nil
        }
    }

    /// 앞뒤 공백을 뺀 정수(ms). 기존 JSON 숫자 표현에서 정확히 왕복할 수 없는 값은 nil.
    private static func durationMs(_ text: String) -> Int? {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard let v = Int(t), Int(exactly: Double(v)) == v else { return nil }
        return v
    }
}

/// 설정 창 우측의 키 하나 편집값(D9 이름, 대상 앱, LED 색·효과, 동작). 바인딩은 앱을 고르면 생긴다.
nonisolated struct KeyEdit: Sendable, Equatable {
    var keyId: Int
    var name: String
    var app: AppRef?
    /// HEX 입력 글자(# 허용)
    var colorText: String
    var effect: LEDEffectEdit
    var action: ActionEditor

    init(keyId: Int, device: DeviceConfig?) {
        self.keyId = keyId
        name = device?.keyName(forKeyID: keyId) ?? ""
        let binding = device?.binding(forKeyID: keyId)
        app = binding?.app
        colorText = binding?.ledColor.hex ?? ""
        effect = LEDEffectEdit(effect: binding?.ledEffect ?? .steady)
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
    var opensApp: Bool { action.kind == .activateApp }
    var effectiveEffectEdit: LEDEffectEdit { opensApp ? LEDEffectEdit() : effect }

    /// Q1: 대상 앱은 있는데 동작이 지정되지 않음(동작 탭 이름 옆 주황 점). 바인딩이 없는 빈 키는 해당 없음.
    var actionUnspecified: Bool { app != nil && action.action == nil }

    /// 저장을 막는 입력 오류. 바인딩이 있을 때만 색을 검사한다.
    var blockingProblem: String? {
        guard app != nil else { return nil }
        if colorValue == nil { return "LED 색은 6자리 HEX(예: 00E5FF)여야 합니다" }
        return effectiveEffectEdit.problem ?? action.blockingProblem
    }
}
