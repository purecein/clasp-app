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
    private(set) var saveMessage: String?
    private(set) var installedCache: [String: Bool] = [:]

    init(coordinator: Coordinator) {
        self.coordinator = coordinator
    }

    // MARK: 창 열림·닫힘 (Q5)

    /// 창이 실제로 보이게 됐을 때(처음 열림, 다시 열림, 최소화 해제). draft는 없을 때만 새로 만든다.
    func windowShown() {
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

    func selectApp(_ entry: AppEntry) {
        guard var e = edit else { return }
        if e.app == nil {
            // D5: 바인딩을 만들 때 기본 색을 채운다
            let others = draft?.work.bindings.filter { $0.keyId != e.keyId } ?? []
            e.colorText = LEDPalette.defaultColor(forApp: entry.bundleId, existing: others).hex
        }
        e.app = entry.ref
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
