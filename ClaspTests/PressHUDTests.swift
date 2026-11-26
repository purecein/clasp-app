//
//  PressHUDTests.swift
//  ClaspTests
//

import CoreGraphics
import Testing
@testable import Clasp

/// 키 누름 표시의 화면 선택(Q6)과 표시 여부(Q3·Q7) 순수 함수. 화면 배치는 임의의 예시 사각형이다(장치 데이터 아님).
struct PressHUDTests {
    // 기본 화면 1440×900, 그 오른쪽 위에 외부 화면 1920×1080 (AppKit 좌표, 아래쪽 원점)
    static let main = CGRect(x: 0, y: 0, width: 1440, height: 900)
    static let external = CGRect(x: 1440, y: 200, width: 1920, height: 1080)
    static let screens = [main, external]

    @Test func windowOnSecondScreen() {
        let w = CGRect(x: 1600, y: 300, width: 800, height: 600)
        #expect(PressHUDScreenPicker.pick(windowRect: w, screens: Self.screens, mouse: CGPoint(x: 10, y: 10)) == 1)
    }

    @Test func windowStraddlingPicksLargerOverlap() {
        let w = CGRect(x: 1240, y: 300, width: 800, height: 400)  // 메인 200 폭, 외부 600 폭
        #expect(PressHUDScreenPicker.pick(windowRect: w, screens: Self.screens, mouse: CGPoint(x: 10, y: 10)) == 1)
        let w2 = CGRect(x: 600, y: 300, width: 1000, height: 400)  // 메인 840, 외부 160
        #expect(PressHUDScreenPicker.pick(windowRect: w2, screens: Self.screens, mouse: CGPoint(x: 1500, y: 500)) == 0)
    }

    @Test func noWindowUsesMouseScreen() {
        #expect(PressHUDScreenPicker.pick(windowRect: nil, screens: Self.screens, mouse: CGPoint(x: 2000, y: 600)) == 1)
        #expect(PressHUDScreenPicker.pick(windowRect: nil, screens: Self.screens, mouse: CGPoint(x: 100, y: 100)) == 0)
    }

    @Test func windowOutsideAllScreensFallsBackToMouse() {
        let w = CGRect(x: 5000, y: 5000, width: 100, height: 100)
        #expect(PressHUDScreenPicker.pick(windowRect: w, screens: Self.screens, mouse: CGPoint(x: 2000, y: 600)) == 1)
    }

    @Test func nothingMatchesReturnsNil() {
        #expect(PressHUDScreenPicker.pick(windowRect: nil, screens: Self.screens, mouse: CGPoint(x: -50, y: -50)) == nil)
        #expect(PressHUDScreenPicker.pick(windowRect: nil, screens: [], mouse: .zero) == nil)
    }

    @Test func cgToAppKitFlipsY() {
        // CG: 위쪽 원점. 기본 화면 높이 900에서 위에서 100, 높이 300인 창 → AppKit y = 900 - 400 = 500
        let r = PressHUDScreenPicker.appKitRect(fromCG: CGRect(x: 50, y: 100, width: 200, height: 300), primaryHeight: 900)
        #expect(r == CGRect(x: 50, y: 500, width: 200, height: 300))
        // 기본 화면 위쪽(CG y 음수)에 있는 외부 화면의 창은 AppKit에서 900 위로 올라간다
        let up = PressHUDScreenPicker.appKitRect(fromCG: CGRect(x: 0, y: -500, width: 100, height: 100), primaryHeight: 900)
        #expect(up.minY == 1300)
    }

    @Test func policy() {
        #expect(PressHUDPolicy.shouldShow(pressHudEnabled: true, paused: false, settingsWindowOpen: false))
        #expect(!PressHUDPolicy.shouldShow(pressHudEnabled: false, paused: false, settingsWindowOpen: false))
        #expect(!PressHUDPolicy.shouldShow(pressHudEnabled: true, paused: true, settingsWindowOpen: false))
        #expect(!PressHUDPolicy.shouldShow(pressHudEnabled: true, paused: false, settingsWindowOpen: true))
    }
}
