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
    /// 선택한 칸들(항상 1칸 이상). 1칸이면 키 하나 편집, 2칸 이상이면 일괄 지정 패널(D8)
    private(set) var selectedKeys: Set<Int> = [0]
    /// 키 하나 편집 중인 키(선택이 1칸일 때)
    var selectedKey: Int? { selectedKeys.count == 1 ? selectedKeys.first : nil }
    var isMultiSelect: Bool { selectedKeys.count > 1 }
    /// 일괄 지정 패널의 입력(nil = 바꾸지 않음). 선택이 바뀌거나 적용·취소하면 비운다.
    var bulkApp: AppRef?
    var bulkColorText: String?
    /// LED 효과 편집 상태(D14). 선택이 바뀔 때 선택 키 요약값으로 초기화(같은 값 = 그 값,
    /// 여러 값·없음 = 기본값). 초기값과 다르면 적용 대상이 된다.
    var bulkEffect: LEDEffectEdit = LEDEffectEdit()
    private var bulkEffectBaseline: LEDEffectEdit = LEDEffectEdit()
    /// Q2 확인을 기다리는 일괄 적용(바꾸기 → 동작 지우고 적용, 취소 → 아무것도 안 함)
    private(set) var pendingBulk: BulkPlan?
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

    /// 설정 창 사이드바 항목(P7s, 설계 8.2 v0.25). 화면 전환은 이 상태로(새 창·시트 아님).
    /// 사이드바 이동은 draft를 건드리지 않고 Q4(저장 안 한 변경 확인)도 묻지 않는다.
    enum SettingsScreen: Sendable, Equatable {
        case keyLayout   // 키 배치(기본, 8.2)
        case device      // 장치(8.4)
        case appPlugins  // 앱 플러그인(8.5; L4 전 빈 화면)
        case general     // 일반(8.6)
    }

    /// 키 상세(키 하나·여러 키 공통)의 탭. 마지막으로 연 탭은 다른 키를 선택해도 유지한다(8.2).
    enum KeyDetailTab: Sendable, Equatable {
        case action  // 동작(기본)
        case led     // LED
    }

    /// 지금 선택된 사이드바 항목(요청 상태). 실제 보이는 화면은 `effectiveScreen`.
    private(set) var screen: SettingsScreen = .keyLayout
    /// 지금 보이는 사이드바 항목. 선택된 장치가 없으면 장치 화면부터(D11 첫 실행, 8.4).
    var effectiveScreen: SettingsScreen { coordinator.activeDevice == nil ? .device : screen }
    /// 마지막으로 연 키 상세 탭(기본 동작).
    private(set) var selectedTab: KeyDetailTab = .action

    func selectScreen(_ screen: SettingsScreen) { self.screen = screen }
    func selectTab(_ tab: KeyDetailTab) { selectedTab = tab }

    /// 종료 요청(applicationShouldTerminate)에서 draft를 물어보기 위한 접근점
    static weak var current: SettingsModel?
    @ObservationIgnored weak var window: NSWindow?

    // MARK: 실행해 보기 (제안 ②)

    enum TrialStatus: Equatable {
        case running
        case done(TrialOutcome)
    }

    private(set) var trialStatus: TrialStatus?
    @ObservationIgnored private let trialRunner = TrialRunner()
    /// 앱 실행·종료나 설정 창 활성화 때 올려서 버튼 상태(대상 앱 실행 중 여부)를 다시 그리게 한다.
    private(set) var runningTick = 0
    @ObservationIgnored private var observers: [(center: NotificationCenter, token: any NSObjectProtocol)] = []

    init(coordinator: Coordinator) {
        self.coordinator = coordinator
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append((workspace, workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.runningTick &+= 1 }
            }))
        }
        let center = NotificationCenter.default
        observers.append((center, center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.runningTick &+= 1 }  // ②에서 대상 앱을 쓰다가 돌아왔을 때 등
        }))
    }

    isolated deinit {
        for o in observers { o.center.removeObserver(o.token) }
    }

    func isAppRunning(_ bundleId: String) -> Bool {
        _ = runningTick
        return coordinator.appMonitor.runningBundleIds.contains(bundleId)
    }

    /// ① 앱 메뉴에서 고르기 가능 여부(편집 중인 키의 대상 앱 기준)
    var menuPickerAvailability: MenuPickerPolicy.Availability {
        let id = edit?.app?.bundleId
        return MenuPickerPolicy.availability(bundleId: id, appRunning: id.map(isAppRunning) ?? false, accessibilityTrusted: AXIsProcessTrusted())
    }

    /// ② 실행해 보기 가능 여부. 저장 전 편집본의 동작으로 판단한다.
    var trialAvailability: TrialRunPolicy.Availability {
        let id = edit?.app?.bundleId
        return TrialRunPolicy.availability(action: edit?.action.action, bundleId: id, appRunning: id.map(isAppRunning) ?? false,
                                           accessibilityTrusted: AXIsProcessTrusted())
    }

    /// 편집본의 동작을 한 번 실행한다(대상 앱을 앞으로 가져온 뒤, D2 예외). 결과는 trialStatus에 남는다.
    func runTrial() {
        guard trialAvailability.isReady, trialStatus != .running,
              let action = edit?.action.action, let bundleId = edit?.app?.bundleId else { return }
        trialStatus = .running
        let keyId = edit?.keyId
        Logger.ui.info("실행해 보기 시작 bundleId=\(bundleId, privacy: .public) 동작=\(action.summary, privacy: .public)")
        Task { [trialRunner] in
            let outcome = await trialRunner.run(action, bundleId: bundleId)
            // 그 사이 창이 닫히거나 다른 키를 골랐으면 결과를 남기지 않는다(로그에는 남아 있다).
            trialStatus = (draft != nil && selectedKey == keyId) ? .done(outcome) : nil
        }
    }

    // MARK: 장치에서 미리보기 (제안 ③)

    var previewAvailability: LEDPreviewPolicy.Availability { coordinator.previewAvailability }
    var previewKeyId: Int? { coordinator.previewKeyId }

    /// 키 하나 편집의 미리보기: 편집 중인 색·효과(저장 전)를 그 키에 켠다.
    func previewSingle() {
        guard let e = edit, let color = e.colorValue else { return }
        coordinator.startLEDPreview(keyId: e.keyId, color: color, effect: e.effect.effect)
    }

    /// 일괄 패널의 미리보기. ledPreview는 한 번에 한 키(6.2)라서 선택한 키 중 가장 작은 번호 하나에 켠다.
    var bulkPreviewKey: Int? { selectedKeys.min() }

    /// 일괄 패널에서 미리볼 색: 입력한 색, 없으면 선택한 키들의 색이 모두 같을 때 그 색
    var bulkPreviewColor: RGB? {
        if let c = bulkColor { return c }
        if bulkColorText == nil, case .same(let hex) = bulkColorValue { return RGB(hex: hex) }
        return nil
    }

    func previewBulk() {
        guard let key = bulkPreviewKey, let color = bulkPreviewColor else { return }
        coordinator.startLEDPreview(keyId: key, color: color, effect: bulkEffect.effect)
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

    // MARK: 장치 선택 화면 (D11, 8.4)

    /// 선택된 장치가 있어야 키 배치 화면으로 돌아갈 수 있다.
    var canCloseDeviceChooser: Bool { coordinator.activeDevice != nil }

    /// 사이드바 "장치" 또는 키 배치 화면의 장치 표시로 연다(8.4).
    func openDeviceChooser() { screen = .device }
    func closeDeviceChooser() { screen = .keyLayout }

    // MARK: 일반 화면 (8.6)

    func openGeneral() { screen = .general }
    func closeGeneral() { screen = .keyLayout }

    /// 장치를 전환한 뒤: 새 활성 장치의 keys·bindings로 편집본을 새로 만들고 키 배치 화면으로 돌아간다.
    /// (전환 전에 저장·버리기는 Q4대로 이미 물었으므로 이전 편집본은 남아 있지 않다.)
    func deviceSwitched() {
        screen = .keyLayout
        edit = nil
        clearBulkInput()
        draft = SettingsDraft(config: coordinator.config)
        installedCache = [:]
        refreshInstalled()
        saveMessage = nil
        selectedKeys = [0]
        resetBulkEffect()
        reloadEdit()
        Logger.ui.info("설정 창: 장치 전환 뒤 편집본을 새 장치로 다시 만듦")
    }

    // MARK: 창 열림·닫힘 (Q5)

    /// 창이 실제로 보이게 됐을 때(처음 열림, 다시 열림, 최소화 해제). draft는 없을 때만 새로 만든다.
    func windowShown() {
        Self.current = self
        ActivationPolicyController.settingsWindowShown()
        coordinator.settingsWindowOpen = true
        coordinator.onKeyFound = { [weak self] id in self?.keyFound(id) }
        if draft == nil {
            draft = SettingsDraft(config: coordinator.config)
            installedCache = [:]
            refreshInstalled()
            saveMessage = nil
            reloadSelection()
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
        ActivationPolicyController.settingsWindowClosed()
        coordinator.settingsWindowOpen = false
        coordinator.onKeyFound = nil
        coordinator.cancelLEDPreview(reason: "설정 창 닫힘")
        trialStatus = nil
        draft = nil
        edit = nil
        screen = .keyLayout
        clearBulkInput()
        resetBulkEffect()
        foundTask?.cancel()
        foundKey = nil
        Logger.ui.info("설정 창 닫힘(키 찾기 끔)")
    }

    // MARK: 선택

    /// 한 칸 선택(일반 클릭, 키 찾기). 여러 칸 선택은 해제된다.
    func select(_ keyId: Int) {
        guard (0..<KeyLayout.rows * KeyLayout.columns).contains(keyId) else { return }
        setSelection([keyId])
    }

    /// 여러 칸 선택(⌘-클릭, 드래그). 비면 무시, 1칸이면 키 하나 편집.
    func setSelection(_ keys: Set<Int>) {
        let valid = keys.filter { (0..<KeyLayout.rows * KeyLayout.columns).contains($0) }
        guard !valid.isEmpty, !(valid == selectedKeys && valid.count > 1 && edit == nil) else { return }
        selectedKeys = valid
        clearBulkInput()
        resetBulkEffect()
        reloadEdit()
    }

    func toggleSelection(_ keyId: Int) {
        setSelection(KeyGridGeometry.toggled(selectedKeys, keyId))
    }

    private func reloadSelection() { setSelection(selectedKeys) }

    private func reloadEdit() {
        if trialStatus != .running { trialStatus = nil }
        loadingEdit = true
        if let id = selectedKey {
            edit = KeyEdit(keyId: id, device: draft?.work)
        } else {
            edit = nil
        }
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
        reloadEdit()  // 이름은 draft에 남아 있으므로 그대로 다시 읽는다
    }

    // MARK: 일괄 지정 (D8, Q2, Q4)

    private var selectedList: [Int] { selectedKeys.sorted() }

    private func clearBulkInput() {
        bulkApp = nil
        bulkColorText = nil
        pendingBulk = nil
    }

    /// 일괄 효과 편집 상태를 선택 키 요약값으로 다시 채운다(같은 값 = 그 값, 여러 값·없음 = 기본값).
    private func resetBulkEffect() {
        switch draft?.work.bulkEffect(forKeys: selectedList) {
        case .same(let effect): bulkEffect = LEDEffectEdit(effect: effect)
        default: bulkEffect = LEDEffectEdit()
        }
        bulkEffectBaseline = bulkEffect
    }

    var bulkAppValue: BulkValue<AppRef> { draft?.work.bulkApp(forKeys: selectedList) ?? .unset }
    var bulkColorValue: BulkValue<String> { draft?.work.bulkColor(forKeys: selectedList) ?? .unset }
    var bulkEffectValue: BulkValue<LEDEffect> { draft?.work.bulkEffect(forKeys: selectedList) ?? .unset }

    /// 입력한 색(HEX가 틀리면 nil)
    var bulkColor: RGB? { bulkColorText.flatMap { HexColor.parse($0) } }

    /// 색 입력이 있는데 HEX가 틀림
    var bulkColorInvalid: Bool { bulkColorText != nil && bulkColor == nil }

    /// 효과가 초기값과 달라져서 적용 대상이 되는가(같으면 바꾸지 않음)
    var bulkEffectChanged: Bool { bulkEffect != bulkEffectBaseline }

    /// 효과가 적용 대상인데 입력이 잘못됐으면 적용을 막는다
    var bulkEffectProblem: String? { bulkEffectChanged ? bulkEffect.problem : nil }

    var bulkInput: BulkInput {
        BulkInput(app: bulkApp, color: bulkColor, effect: bulkEffectChanged ? bulkEffect.effect : nil)
    }

    var bulkPlan: BulkPlan? { draft?.work.bulkPlan(keys: selectedList, input: bulkInput) }

    var canApplyBulk: Bool {
        isMultiSelect && !bulkInput.isEmpty && !bulkColorInvalid && bulkEffectProblem == nil && pendingBulk == nil
    }

    /// "선택한 키에 적용". 동작이 지워질 키가 있으면 확인(Q2)을 먼저 묻는다. 확인 전에는 draft가 바뀌지 않는다.
    func applyBulk() {
        guard canApplyBulk, let plan = bulkPlan else { return }
        if plan.clearKeys.isEmpty {
            commitBulk(clearActions: false)
        } else {
            pendingBulk = plan
        }
    }

    func confirmPendingBulk() {
        guard pendingBulk != nil else { return }
        commitBulk(clearActions: true)
    }

    func cancelPendingBulk() { pendingBulk = nil }

    private func commitBulk(clearActions: Bool) {
        let input = bulkInput
        pendingBulk = nil
        draft?.applyBulk(keys: selectedList, input: input, clearActions: clearActions)
        refreshInstalled()
        clearBulkInput()
        resetBulkEffect()
        Logger.ui.info("일괄 지정 적용(draft): 키 \(self.selectedKeys.count)개")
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
        clearBulkInput()
        resetBulkEffect()
        reloadEdit()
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
