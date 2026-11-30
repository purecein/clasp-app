//
//  PressFlashCandidateTests.swift
//  ClaspTests
//

#if DEBUG
import ClaspDevice
import Testing
@testable import Clasp

/// pressFlash 후보 순수 타입 테스트(P7f, D14, F17). 장치 동작 자체는 여기서 검증하지 않는다(사용자 확인 [미확인]).
struct PressFlashCandidateTests {
    // MARK: 8개 조합 순서

    /// Light Mode BlinkOnce9 / BreathingOnce3 / FadeIn15 / Fadeout14 × Trigger PressLightUp1 / PressFadeIn3.
    /// Light Mode 바깥·Trigger 안쪽 순서. number 1~8. (F17 값표의 이름·값만 쓴다; 프레임을 지어내지 않음.)
    @Test func allHasEightCombinationsInOrder() {
        let all = PressFlashCandidate.all
        #expect(all.count == 8)

        let lightModes: [(mode: UInt8, name: String)] = [
            (9, "Blink Once"),      // Blink Once 9
            (3, "Breathing Once"),  // Breathing Once 3
            (15, "Fade In"),        // Fade In 15
            (14, "Fade out"),       // Fade out 14
        ]
        let triggers: [(trigger: UInt8, name: String)] = [
            (1, "Press Light Up"),  // Press Light Up 1
            (3, "Press Fade In"),   // Press Fade In 3
        ]

        var expected: [PressFlashCandidate] = []
        for lm in lightModes {
            for t in triggers {
                expected.append(PressFlashCandidate(
                    lightMode: lm.mode, trigger: t.trigger,
                    lightModeName: lm.name, triggerName: t.name,
                    number: expected.count + 1
                ))
            }
        }
        #expect(all == expected)

        // number 1...8 일치 + id
        #expect(all.map(\.number) == Array(1...8))
        #expect(all.map(\.id) == Array(1...8))

        // Light Mode 바깥·Trigger 안쪽 명시 확인
        #expect(all.map(\.lightMode) == [9, 9, 3, 3, 15, 15, 14, 14])
        #expect(all.map(\.trigger) == [1, 3, 1, 3, 1, 3, 1, 3])

        // 첫 칸/마지막 칸
        #expect(all.first == PressFlashCandidate(lightMode: 9, trigger: 1, lightModeName: "Blink Once", triggerName: "Press Light Up", number: 1))
        #expect(all.last == PressFlashCandidate(lightMode: 14, trigger: 3, lightModeName: "Fade out", triggerName: "Press Fade In", number: 8))
    }

    // MARK: effect

    /// 후보를 장치 효과로. on/off 시간(nil=보존)·[23] 상위 비트 보존. Light Mode/Trigger만 지정.
    @Test func effectHasNilOnOffTimesPreserved() {
        for candidate in PressFlashCandidate.all {
            let e = candidate.effect
            #expect(e == DeviceLEDEffect(lightMode: candidate.lightMode, trigger: candidate.trigger))
            #expect(e.onTime == nil)   // nil=보존
            #expect(e.offTime == nil)  // nil=보존
        }
    }

    // MARK: 순환 wrapped / advanced / current

    @Test func wrappedWrapsBothDirectionsAndZeroCount() {
        let count = PressFlashCandidate.all.count
        #expect(PressFlashCandidate.wrapped(0, count: count) == 0)
        #expect(PressFlashCandidate.wrapped(7, count: count) == 7)
        #expect(PressFlashCandidate.wrapped(8, count: count) == 0)    // 끝→처음
        #expect(PressFlashCandidate.wrapped(9, count: count) == 1)
        #expect(PressFlashCandidate.wrapped(-1, count: count) == 7)   // 앞→끝
        #expect(PressFlashCandidate.wrapped(-8, count: count) == 0)
        #expect(PressFlashCandidate.wrapped(16, count: count) == 0)
        #expect(PressFlashCandidate.wrapped(3, count: 0) == 0)        // count 0 → 0
        #expect(PressFlashCandidate.wrapped(-3, count: 0) == 0)
    }

    @Test func advancedMovesAndWraps() {
        let count = PressFlashCandidate.all.count
        #expect(PressFlashCandidate.advanced(0, by: 1, count: count) == 1)
        #expect(PressFlashCandidate.advanced(7, by: 1, count: count) == 0)   // 순환
        #expect(PressFlashCandidate.advanced(0, by: -1, count: count) == 7)  // 역방향 순환
        #expect(PressFlashCandidate.advanced(3, by: 8, count: count) == 3)
        #expect(PressFlashCandidate.advanced(3, by: -8, count: count) == 3)
        #expect(PressFlashCandidate.advanced(2, by: 0, count: count) == 2)
        #expect(PressFlashCandidate.advanced(0, by: 1, count: 0) == 0)       // count 0 → 0
    }

    @Test func currentReturnsWrappedCandidate() {
        let all = PressFlashCandidate.all
        #expect(PressFlashCandidate.current(at: 0) == all[0])
        #expect(PressFlashCandidate.current(at: 7) == all[7])
        #expect(PressFlashCandidate.current(at: 8) == all[0])    // 순환
        #expect(PressFlashCandidate.current(at: -1) == all[7])   // 역방향 순환
        // 빈 리스트 → nil
        #expect(PressFlashCandidate.current(at: 0, in: []) == nil)
        // 커스텀 리스트
        let one = [all[3]]
        #expect(PressFlashCandidate.current(at: 5, in: one) == all[3])
    }
}
#endif
