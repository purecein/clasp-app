//
//  SettingsModel.swift
//  Clasp
//

import AppKit
import ClaspDevice
import Observation
import OSLog

/// 설정 창의 상태(P7a). 편집은 draft에만 하고 "저장"을 눌러야 Coordinator에 반영한다(Q4).
/// 창이 열릴 때 현재 config에서 draft를 새로 만들고, 닫힐 때 버린다.
@MainActor
@Observable
final class SettingsModel {
    @ObservationIgnored let coordinator: Coordinator
    @ObservationIgnored let catalog = AppCatalog()

    private(set) var draft: SettingsDraft?
    private(set) var selectedKey: Int? = 0
    /// 키 찾기로 방금 눌린 칸(잠깐 초록 점선, 화면 설계 5절)
    private(set) var foundKey: Int?
    var edit: KeyEdit? {
        didSet {
            guard !loadingEdit, let edit, edit != oldValue else { return }
            draft?.apply(edit)
            refreshInstalled()
        }
    }
    @ObservationIgnored private var loadingEdit = false
    @ObservationIgnored private var foundTask: Task<Void, Never>?
    /// 동작 삭제 확인을 기다리는 앱 변경(Q2)
    private(set) var pendingApp: AppEntry?
    private(set) var saveMessage: String?
    private(set) var installedCache: [String: Bool] = [:]

    /// 종료 요청(applicationShouldTerminate)에서 draft를 물어보기 위한 접근점
    static weak var current: SettingsModel?
    @ObservationIgnored weak var window: NSWindow?

    init(coordinator: Coordinator) {
        self.coordinator = coordinator
    }

    /// 저장하지 않은 변경이 있을 때 저장 / 저장 안 함 / 취소를 시트로 묻는다(Q4). leave(true) = 떠나도 됨(저장했거나 버림), false = 머문다.
    /// 저장이 실패하거나 입력 오류면 false(이유는 하단에 표시).
    func askBeforeLeaving(in window: NSWindow, leave: @escaping @MainActor (Bool) -> Void) {
        let alert = NSAlert()
        alert.messageText = "저장하지 않은 변경이 있습니다"
        alert.informativeText = "저장하지 않고 닫으면 이번에 바꾼 내용이 사라집니다."
        alert.addButton(withTitle: "저장")
        alert.addButton(withTitle: "저장 안 함")
        alert.addButton(withTitle: "취소")
        alert.beginSheetModal(for: window) { [weak self] response in
            MainActor.assumeIsolated {
                switch response {
                case .alertFirstButtonReturn: leave(self?.save() ?? false)
                case .alertSecondButtonReturn:
                    self?.cancel()
                    leave(true)
                default: leave(false)
                }
            }
        }
    }

    /// 종료 요청: 변경이 있으면 설정 창을 앞으로 내고 묻는다(Clasp 자신의 창이라 D2와 무관). 없으면 바로 true.
    func confirmTermination(_ done: @escaping @MainActor (Bool) -> Void) {
        guard hasChanges, let window else { done(true); return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        askBeforeLeaving(in: window, leave: done)
    }

    // MARK: 창 열림·닫힘 (Q5)

    /// 창이 실제로 보이게 됐을 때(처음 열림, 다시 열림, 최소화 해제). draft는 없을 때만 새로 만든다.
    func windowShown() {
        Self.current = self
        coordinator.settingsWindowOpen = true
        coordinator.onKeyFound = { [weak self] id in self?.keyFound(id) }
        if draft == nil {
            draft = SettingsDraft(config: coordinator.config)
            installedCache = [:]
            refreshInstalled()
            saveMessage = nil
            select(selectedKey ?? 0)
        }
        Logger.ui.info("설정 창 열림(키 찾기 켬)")
    }

    /// 최소화처럼 보이지 않게 됐지만 닫지는 않은 경우: 키 찾기만 끈다(draft 유지).
    func windowHidden() {
        coordinator.settingsWindowOpen = false
        coordinator.onKeyFound = nil
        Logger.ui.info("설정 창 보이지 않음(키 찾기 끔, 편집 내용 유지)")
    }

    /// 창이 닫힘: draft를 버린다(저장 여부는 닫기 전에 이미 물었다).
    func windowClosed() {
        coordinator.settingsWindowOpen = false
        coordinator.onKeyFound = nil
        draft = nil
        edit = nil
        foundTask?.cancel()
        foundKey = nil
        Logger.ui.info("설정 창 닫힘(키 찾기 끔)")
    }

    // MARK: 선택

    func select(_ keyId: Int) {
        guard (0..<KeyLayout.rows * KeyLayout.columns).contains(keyId) else { return }
        selectedKey = keyId
        loadingEdit = true
        edit = KeyEdit(keyId: keyId, device: draft?.work)
        loadingEdit = false
    }

    /// 키패드 키를 누르면 그 칸을 고른다(동작 실행 없음, Q5). 편집 중이던 키 값은 이미 draft에 들어 있다.
    private func keyFound(_ keyId: Int) {
        select(keyId)
        foundKey = keyId
        foundTask?.cancel()
        foundTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled else { return }
            self?.foundKey = nil
        }
    }

    // MARK: 편집

    /// 앱을 고른 요청. 동작이 있는 키의 앱을 바꾸면 확인을 먼저 묻는다(Q2). 확인 전에는 draft가 바뀌지 않는다.
    func requestApp(_ entry: AppEntry) {
        if edit?.appChangeClearsAction(to: entry.bundleId) == true {
            pendingApp = entry
        } else {
            selectApp(entry, clearAction: false)
        }
    }

    func confirmPendingApp() {
        guard let entry = pendingApp else { return }
        pendingApp = nil
        selectApp(entry, clearAction: true)
    }

    func cancelPendingApp() { pendingApp = nil }

    private func selectApp(_ entry: AppEntry, clearAction: Bool) {
        guard var e = edit else { return }
        if e.app == nil {
            // D5: 바인딩을 만들 때 기본 색을 채운다
            let others = draft?.work.bindings.filter { $0.keyId != e.keyId } ?? []
            e.colorText = LEDPalette.defaultColor(forApp: entry.bundleId, existing: others).hex
        }
        e.replaceApp(entry.ref, clearAction: clearAction)
        edit = e
    }

    func setColor(hex: String) {
        edit?.colorText = hex
    }

    func deleteBinding() {
        guard let keyId = edit?.keyId else { return }
        draft?.deleteBinding(forKey: keyId)
        select(keyId)  // 이름은 draft에 남아 있으므로 그대로 다시 읽는다
    }

    // MARK: 저장·취소 (Q4)

    var hasChanges: Bool { draft?.hasChanges ?? false }

    /// 저장을 막는 입력 오류(선택한 키의 HEX·지연). 다른 키는 입력 시점에 이미 유효한 값만 draft에 들어간다.
    var blockingProblem: String? { edit?.blockingProblem }

    var canSave: Bool { hasChanges && blockingProblem == nil && coordinator.canSaveConfig }

    @discardableResult
    func save() -> Bool {
        guard let d = draft, d.hasChanges else { return true }
        if let problem = blockingProblem {
            saveMessage = problem
            return false
        }
        guard coordinator.saveKeyEdits(d) else {
            saveMessage = coordinator.canSaveConfig ? "저장하지 못했습니다(메뉴의 설정 파일 알림 참고)" : "설정 파일 보호 중이라 저장하지 않았습니다"
            return false
        }
        draft?.markSaved()
        saveMessage = nil
        return true
    }

    func cancel() {
        draft?.revert()
        saveMessage = nil
        if let k = selectedKey { select(k) }
    }

    // MARK: 칸

    /// 바인딩된 앱의 설치 여부(LaunchServices 조회)를 draft가 바뀔 때만 갱신한다(렌더링마다 묻지 않는다).
    func refreshInstalled() {
        for b in draft?.work.bindings ?? [] where installedCache[b.app.bundleId] == nil {
            installedCache[b.app.bundleId] = AppCatalog.isInstalled(bundleId: b.app.bundleId)
        }
    }

    func cell(_ keyId: Int) -> CellInfo? {
        guard let device = draft?.work else { return nil }
        return CellInfo.make(keyId: keyId, device: device, running: coordinator.appMonitor.runningBundleIds) { id in
            installedCache[id] ?? true
        }
    }

    var deviceTitle: String { coordinator.activeDevice?.match.product ?? "장치 없음" }
}
