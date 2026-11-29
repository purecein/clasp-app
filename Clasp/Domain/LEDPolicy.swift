//
//  LEDPolicy.swift
//  Clasp
//

import ClaspDevice

/// LED 계산에 필요한 바인딩 속성만 뽑은 값. P6a에서 설정 파일의 바인딩에서 만든다.
nonisolated struct LEDBinding: Sendable, Equatable {
    var keyID: Int
    var bundleId: String
    var color: RGB
    /// LED 효과(D14). 필드 없으면 steady로 읽힌다(6.1).
    var effect: LEDEffect = .steady
    /// 동작이 지정되어 있는가. 동작이 없으면 LED는 끈다(Q1).
    var hasAction: Bool
    var opensApp = false

    var effectiveEffect: LEDEffect { opensApp ? .steady : effect }

    func isLit(running: Bool, installed: Bool) -> Bool {
        hasAction && installed && (opensApp || running)
    }
}

/// LED 목표 상태 계산(설계 6.3). 순수 함수만 둔다.
enum LEDPolicy {
    /// 모든 키(0..<keyCount)의 목표 (색, 효과). 끔 = 000000 + steady(D5, 6.3).
    /// 바인딩·동작 없음 또는 미설치 → 끔 / 앱 열기 → 바인딩 색+steady(D15) / 그 외 실행 중 → 바인딩 색+효과(D14).
    /// 같은 키에 바인딩이 둘 이상이면 먼저 나온 것을 쓴다(설정 파일 검증은 P6a).
    /// 미리보기(제안 ③) 중인 키는 위 규칙과 관계없이 미리보기 색+효과가 우선한다(5.1, 6.2).
    static func target(bindings: [LEDBinding], running: Set<String>, keyCount: Int,
                       uninstalled: Set<String> = [], preview: LEDPreview? = nil) -> [Int: LEDState] {
        var result: [Int: LEDState] = [:]
        for key in 0..<keyCount { result[key] = .off }
        var seen: Set<Int> = []
        for binding in bindings where (0..<keyCount).contains(binding.keyID) {
            guard seen.insert(binding.keyID).inserted else { continue }
            if binding.isLit(running: running.contains(binding.bundleId), installed: !uninstalled.contains(binding.bundleId)) {
                result[binding.keyID] = LEDState(color: binding.color, effect: binding.effectiveEffect.deviceEffect)
            }
        }
        if let preview, (0..<keyCount).contains(preview.keyId) {
            result[preview.keyId] = LEDState(color: preview.color, effect: (preview.effect ?? .steady).deviceEffect)
        }
        return result
    }

    /// 목표와 장치에 마지막으로 쓴 값이 다른 키(오름차순). 값이 없는 키(무효화 상태)는 바뀐 것으로 본다.
    /// 비교는 색+효과를 함께 본다(6.3). `among`이 있으면 그 키 안에서만 고른다.
    static func changedKeys(target: [Int: LEDState], current: [Int: LEDState], among: Set<Int>? = nil) -> [Int] {
        target.keys.sorted().filter { key in
            if let among, !among.contains(key) { return false }
            guard let now = current[key], let wanted = target[key] else { return true }
            return now != wanted
        }
    }

    /// 앱 실행·종료로 갱신할 키. 앱 열기 키의 목표는 실행 상태와 무관하다.
    static func keysAffectedByRunningChange(_ bundleIds: Set<String>, bindings: [LEDBinding]) -> Set<Int> {
        Set(bindings.filter { !$0.opensApp && bundleIds.contains($0.bundleId) }.map(\.keyID))
    }
}
