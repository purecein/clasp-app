//
//  PressFlashCandidate.swift
//  Clasp
//

#if DEBUG
import ClaspDevice

/// pressFlash(누르면 다시 켜짐) 장치 방식 후보 하나(설계 D14 `pressFlash`, F17). 순수 값.
///
/// P7f "pressFlash 후보 순서대로 쓰기" 진단용. Light Mode + Trigger 조합만 시험한다.
/// - 현재 켜짐 색 유지: RGB는 현재값 그대로 다시 쓴다(바꾸지 않음. `setLED`가 RGB를 항상 패치하므로 호출 측이 실제 켜진 색을 넘긴다), [23] 상위(속도) 비트 보존, [25][26] on/off 시간은 현재값/기본 보존(nil). Save 없음.
/// - 실제 장치 동작은 P7f 사용자 확인 전까지 [미확인]. `pressFlash` 채택은 P7g(이 단계는 후보 시험만).
nonisolated struct PressFlashCandidate: Sendable, Equatable, Identifiable {
    /// [23] 하위 4비트 Light Mode(F17 표 값). Blink Once 9 / Breathing Once 3 / Fade In 15 / Fade out 14.
    var lightMode: UInt8
    /// [24] Trigger Event. Press Light Up 1 / Press Fade In 3.
    var trigger: UInt8
    /// F17 표의 Light Mode 이름
    var lightModeName: String
    /// F17 표의 Trigger 이름
    var triggerName: String
    /// 1부터 세는 조합 번호(메뉴 표시용). `all` 안에서의 순서.
    var number: Int

    var id: Int { number }

    /// 이 후보를 장치 효과로. on/off 시간·[23] 상위는 보존(nil).
    var effect: DeviceLEDEffect { DeviceLEDEffect(lightMode: lightMode, trigger: trigger) }

    /// 순서대로 쓰는 8개 조합(P7f): Light Mode **Blink Once(9) / Breathing Once(3) / Fade In(15) / Fade out(14)** ×
    /// Trigger **Press Light Up(1) / Press Fade In(3)**. Light Mode 바깥, Trigger 안쪽 순서. 순환으로 쓴다.
    static let all: [PressFlashCandidate] = {
        let lightModes: [(mode: UInt8, name: String)] = [
            (9, "Blink Once"),       // Blink Once 9
            (3, "Breathing Once"),   // Breathing Once 3
            (15, "Fade In"),         // Fade In 15
            (14, "Fade out"),        // Fade out 14
        ]
        let triggers: [(trigger: UInt8, name: String)] = [
            (1, "Press Light Up"),   // Press Light Up 1
            (3, "Press Fade In"),    // Press Fade In 3
        ]
        var result: [PressFlashCandidate] = []
        for lm in lightModes {
            for t in triggers {
                result.append(PressFlashCandidate(lightMode: lm.mode, trigger: t.trigger, lightModeName: lm.name, triggerName: t.name, number: result.count + 1))
            }
        }
        return result
    }()

    /// 순환 인덱스(0부터). count가 0이면 0.
    static func wrapped(_ index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let r = index % count
        return r < 0 ? r + count : r
    }

    /// `index`에서 `delta`만큼 넘긴 순환 인덱스.
    static func advanced(_ index: Int, by delta: Int, count: Int) -> Int {
        wrapped(index + delta, count: count)
    }

    /// 현재 인덱스의 후보(순환).
    static func current(at index: Int, in list: [PressFlashCandidate] = all) -> PressFlashCandidate? {
        list.isEmpty ? nil : list[wrapped(index, count: list.count)]
    }
}
#endif
