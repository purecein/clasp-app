//
//  SettingsWindowTracker.swift
//  Clasp
//

import AppKit
import OSLog
import SwiftUI

/// 설정 창의 열림·닫힘을 NSWindow에서 직접 추적하고(Coordinator.settingsWindowOpen의 근거), 저장 안 한 변경이 있으면 닫기를 가로채 묻는다.
///
/// 열림 기준: "창이 실제로 보이는가"(NSWindow.isVisible). SwiftUI의 onAppear/onDisappear는 Settings 창을 닫았다 다시 열 때
/// 일관되게 오지 않아 쓰지 않는다. 보이게 됨: didBecomeKey·didDeminiaturize(isVisible 확인). 안 보이게 됨: didMiniaturize(draft 유지),
/// willClose(draft 버림). 다른 창에 가려진 경우(occlusion)는 닫은 게 아니므로 열림으로 본다.
struct SettingsWindowTracker: NSViewRepresentable {
    let model: SettingsModel
    let onShown: () -> Void

    func makeNSView(context: Context) -> TrackerView {
        TrackerView(model: model, onShown: onShown)
    }

    func updateNSView(_ nsView: TrackerView, context: Context) {}

    @MainActor
    final class TrackerView: NSView {
        let model: SettingsModel
        let onShown: () -> Void
        private var observers: [any NSObjectProtocol] = []
        private var closeGuard: CloseGuard?
        private weak var observed: NSWindow?

        init(model: SettingsModel, onShown: @escaping () -> Void) {
            self.model = model
            self.onShown = onShown
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) 사용 안 함") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, window !== observed else { return }
            detach()
            observed = window
            let center = NotificationCenter.default
            func observe(_ name: Notification.Name, _ body: @escaping @MainActor (NSWindow) -> Void) {
                observers.append(center.addObserver(forName: name, object: window, queue: .main) { note in
                    guard let w = note.object as? NSWindow else { return }
                    MainActor.assumeIsolated { body(w) }
                })
            }
            observe(NSWindow.didBecomeKeyNotification) { [weak self] w in self?.refreshVisible(w) }
            observe(NSWindow.didDeminiaturizeNotification) { [weak self] w in self?.refreshVisible(w) }
            observe(NSWindow.didMiniaturizeNotification) { [weak self] _ in self?.model.windowHidden() }
            observe(NSWindow.willCloseNotification) { [weak self] _ in self?.model.windowClosed() }

            let guardObj = CloseGuard(model: model, original: window.delegate)
            closeGuard = guardObj
            window.delegate = guardObj

            // 이 뷰가 창에 붙는 시점에 이미 보이는 경우
            Task { @MainActor [weak self, weak window] in
                if let window { self?.refreshVisible(window) }
            }
        }

        private func refreshVisible(_ window: NSWindow) {
            if window.isVisible {
                model.windowShown()
                onShown()
            }
        }

        private func detach() {
            observers.forEach { NotificationCenter.default.removeObserver($0) }
            observers = []
            if let observed, let closeGuard, observed.delegate === closeGuard { observed.delegate = closeGuard.original }
            closeGuard = nil
        }

        isolated deinit {
            detach()
            model.windowClosed()
        }
    }
}

/// 창 delegate를 감싸 windowShouldClose만 가로챈다. 나머지 delegate 호출은 SwiftUI가 둔 원래 delegate로 넘긴다.
@MainActor
final class CloseGuard: NSObject, NSWindowDelegate {
    let model: SettingsModel
    /// 메인 스레드에서만 만지는 값(AppKit이 메인에서 부른다). responds/forwardingTarget이 nonisolated라 unsafe로 표시한다.
    nonisolated(unsafe) weak var original: (any NSWindowDelegate)?

    init(model: SettingsModel, original: (any NSWindowDelegate)?) {
        self.model = model
        self.original = original
    }

    nonisolated override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (original as AnyObject?)?.responds(to: aSelector) == true
    }

    nonisolated override func forwardingTarget(for aSelector: Selector!) -> Any? {
        (original as AnyObject?)?.responds(to: aSelector) == true ? original : nil
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if let allowed = original?.windowShouldClose?(sender), !allowed { return false }
        guard model.hasChanges else { return true }
        let alert = NSAlert()
        alert.messageText = "저장하지 않은 변경이 있습니다"
        alert.informativeText = "저장하지 않고 닫으면 이번에 바꾼 내용이 사라집니다."
        alert.addButton(withTitle: "저장")
        alert.addButton(withTitle: "저장 안 함")
        alert.addButton(withTitle: "취소")
        alert.beginSheetModal(for: sender) { [model] response in
            switch response {
            case .alertFirstButtonReturn:
                if model.save() { sender.close() }  // 저장 실패·입력 오류면 창을 연 채 둔다(하단에 이유 표시)
            case .alertSecondButtonReturn:
                model.cancel()
                sender.close()
            default:
                break
            }
        }
        return false
    }
}
