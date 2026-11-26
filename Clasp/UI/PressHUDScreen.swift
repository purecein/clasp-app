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

/// 대상 앱의 가장 앞 창 찾기(Q6).
///
/// 방법: CGWindowListCopyWindowInfo(.optionOnScreenOnly). 결과는 앞→뒤 순서이고, 소유 PID(kCGWindowOwnerPID)·bounds·layer·alpha는
/// 화면 기록 권한 없이 읽을 수 있다(창 제목 kCGWindowName과 화면 이미지만 권한 대상이라 쓰지 않는다). 추가 권한 없음.
/// layer 0(일반 창)만 보고, 너무 작은 창(툴팁·그림자 조각 등)은 뺀다.
@MainActor
enum FrontWindowLocator {
    static let minimumSide: CGFloat = 64

    /// pids 중 하나가 소유한 가장 앞 창의 AppKit 좌표 사각형. 없으면 nil.
    static func frontWindowRect(pids: Set<pid_t>) -> CGRect? {
        guard !pids.isEmpty, let primary = NSScreen.screens.first,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        for w in list {
            guard let pid = (w[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value, pids.contains(pid),
                  (w[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  ((w[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1) > 0,
                  let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let cg = CGRect(dictionaryRepresentation: dict),
                  cg.width >= minimumSide, cg.height >= minimumSide
            else { continue }
            return PressHUDScreenPicker.appKitRect(fromCG: cg, primaryHeight: primary.frame.height)
        }
        return nil
    }

    /// 결과에 맞는 화면. 대상 앱 창이 있으면 그 화면, 없으면 마우스가 있는 화면, 그것도 없으면 기본 화면.
    static func targetScreen(bundleId: String?) -> NSScreen? {
        let screens = NSScreen.screens
        var rect: CGRect?
        if let bundleId {
            let pids = Set(NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).map(\.processIdentifier))
            rect = frontWindowRect(pids: pids)
        }
        let index = PressHUDScreenPicker.pick(windowRect: rect, screens: screens.map(\.frame), mouse: NSEvent.mouseLocation)
        Logger.ui.info("키 누름 표시 화면: 앱=\(bundleId ?? "-", privacy: .public) 창=\(rect != nil ? "있음" : "없음", privacy: .public) 선택=\(index.map(String.init) ?? "기본", privacy: .public)")
        return index.map { screens[$0] } ?? screens.first
    }
}
