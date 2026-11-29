//
//  PressHUD.swift
//  Clasp
//

import AppKit
import ClaspDevice
import OSLog
import SwiftUI

/// 키 입력·포커스·활성화를 받지 않는 패널(D2, D13). 이 패널이 앞으로 나오면 대상 앱이 최전면이 아니게 되어 이후 동작이 실행되지 않는다.
///
/// - styleMask: borderless + nonactivatingPanel. 제목 줄·그림자 외 장식 없음
/// - canBecomeKey / canBecomeMain: false (makeKey 호출 자체를 하지 않으며, 호출돼도 키 창이 되지 않음)
/// - ignoresMouseEvents: true (클릭 통과)
/// - hidesOnDeactivate: false (메뉴바 전용 앱이라 비활성 상태가 정상)
/// - level: .statusBar. 일반 창·Dock 위, 전체 화면 앱 Space에서는 fullScreenAuxiliary와 함께 보인다.
///   .screenSaver처럼 더 높이 올리면 메뉴·시스템 UI까지 가리므로 쓰지 않는다.
/// - collectionBehavior: canJoinAllSpaces(모든 Spaces) + fullScreenAuxiliary(전체 화면 앱 위) + stationary(Spaces 전환·Mission Control에 끌려가지 않음)
///   + ignoresCycle(⌘` 창 순환에서 제외)
final class PressHUDPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init() {
        super.init(contentRect: CGRect(origin: .zero, size: PressHUDConfig.size),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        becomesKeyOnlyIfNeeded = true
        isFloatingPanel = true
        animationBehavior = .none
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }
}

/// 키 누름 표시(설계 5.1 PressHUD). 표시 여부 판단은 PressHUDPolicy가 하고, 이 클래스는 요청받은 표시를 그린다.
/// 표시 중 새 누름은 대기 없이 즉시 내용을 바꾸고 타이머를 다시 시작한다.
@MainActor
final class PressHUD {
    private let panel = PressHUDPanel()
    private let hosting = NSHostingView(rootView: PressHUDView(result: KeyPressResult(keyID: 0, outcome: .noBinding)))
    private var hideTask: Task<Void, Never>?
    /// 새 표시마다 올린다. 사라지는 효과 완료 시점에 세대가 같을 때만 창을 내린다.
    private var generation = 0

    init() {
        hosting.frame = CGRect(origin: .zero, size: PressHUDConfig.size)
        panel.contentView = hosting
    }

    func show(_ result: KeyPressResult) {
        generation += 1
        let gen = generation
        hideTask?.cancel()

        hosting.rootView = PressHUDView(result: result)
        let pid: pid_t?
        if case .appActivated(let activation) = result.outcome { pid = activation.pid } else { pid = nil }
        let screen = FrontWindowLocator.targetScreen(bundleId: result.appBundleId, pid: pid)
        if let frame = screen?.frame {
            let size = PressHUDConfig.size
            panel.setFrame(CGRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2,
                                  width: size.width, height: size.height), display: true)
        }
        // 진행 중이던 페이드를 즉시 끊고 불투명하게(교체). makeKey·NSApp.activate는 쓰지 않는다.
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0
            panel.animator().alphaValue = 1
        }
        panel.orderFrontRegardless()

        let hold = PressHUDConfig.duration(for: result.outcome)
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: hold)
            guard !Task.isCancelled else { return }
            self?.fadeOut(generation: gen)
        }
    }

    private func fadeOut(generation gen: Int) {
        guard gen == generation else { return }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = PressHUDConfig.fadeDuration
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            // completionHandler는 메인 스레드에서 호출된다
            MainActor.assumeIsolated {
                guard let self, self.generation == gen else { return }
                self.panel.orderOut(nil)
            }
        }
    }

    /// 즉시 닫는다(일시 정지·종료 등).
    func hideNow() {
        generation += 1
        hideTask?.cancel()
        panel.orderOut(nil)
    }
}
