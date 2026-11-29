//
//  PressHUDScreen.swift
//  Clasp
//

import AppKit
import ClaspDevice
import CoreGraphics
import OSLog

/// 키 누름 표시를 띄울 화면 고르기(Q6, 순수 함수). 좌표는 모두 AppKit 좌표(아래쪽 원점, 기본 화면 왼쪽 아래가 (0,0)).
nonisolated enum PressHUDScreenPicker {
    /// CG 좌표(위쪽 원점, CGWindowList 등) 사각형 → AppKit 좌표. primaryHeight는 메뉴바가 있는 기본 화면(NSScreen.screens[0])의 높이.
    static func appKitRect(fromCG r: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: primaryHeight - r.maxY, width: r.width, height: r.height)
    }

    /// 화면 목록에서 고른 화면의 인덱스.
    /// 1) 대상 앱 가장 앞 창이 있으면: 창과 겹치는 넓이가 가장 큰 화면(같으면 앞의 화면)
    /// 2) 창이 없거나 어느 화면과도 겹치지 않으면: 마우스가 있는 화면
    /// 3) 그것도 없으면 nil(호출 쪽이 기본 화면을 쓴다)
    static func pick(windowRect: CGRect?, screens: [CGRect], mouse: CGPoint) -> Int? {
        if let windowRect {
            var best: (index: Int, area: CGFloat)?
            for (i, s) in screens.enumerated() {
                let r = s.intersection(windowRect)
                guard !r.isNull, r.width > 0, r.height > 0 else { continue }
                let area = r.width * r.height
                if best == nil || area > best!.area { best = (i, area) }
            }
            if let best { return best.index }
        }
        return screens.firstIndex { $0.contains(mouse) }
    }
}

@MainActor
enum FrontWindowLocator {
    /// 결과에 맞는 화면. 대상 앱 창이 있으면 그 화면, 없으면 마우스가 있는 화면, 그것도 없으면 기본 화면.
    static func targetScreen(bundleId: String?, pid: pid_t? = nil) -> NSScreen? {
        let screens = NSScreen.screens
        let pids = pid.map { [$0] } ?? bundleId.map {
            NSRunningApplication.runningApplications(withBundleIdentifier: $0).map(\.processIdentifier)
        } ?? []
        let rect = AppMonitor.frontWindowBounds(pids: Set(pids)).flatMap { bounds in
            screens.first.map { PressHUDScreenPicker.appKitRect(fromCG: bounds, primaryHeight: $0.frame.height) }
        }
        let index = PressHUDScreenPicker.pick(windowRect: rect, screens: screens.map(\.frame), mouse: NSEvent.mouseLocation)
        Logger.ui.info("키 누름 표시 화면: 앱=\(bundleId ?? "-", privacy: .public) 창=\(rect != nil ? "있음" : "없음", privacy: .public) 선택=\(index.map(String.init) ?? "기본", privacy: .public)")
        return index.map { screens[$0] } ?? screens.first
    }
}
