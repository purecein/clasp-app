//
//  SettingsDraftTests.swift
//  ClaspTests
//

import ClaspDevice
import Foundation
import Testing
@testable import Clasp

/// draft 적용·변경 감지·키 이름 규칙·바인딩 삭제·칸 상태·HEX 검증. 장치 바이트 없음.
/// 설정 예시는 설계 6.1·P6a 사용자 결정 형식(Lightroom 메뉴, Logic ⌘B 등 progress.md 확인에 쓴 값).
struct SettingsDraftTests {
    static let json = """
    {
      "schemaVersion": 1, "activeDeviceId": "dev-1",
      "ui": { "pressHud": true }, "pause": { "keepOnRelaunch": true, "paused": false }, "futureRoot": 7,
      "devices": [ {
        "id": "dev-1", "driver": "sayodevice-6x4f",
        "match": { "vendorId": 32905, "productId": 8, "manufacturer": "SayoDevice", "product": "SayoDevice 6x4F", "serial": null },
        "futureDevice": "keep",
        "keys": [ { "keyId": 0, "name": "Web 내보내기", "futureKey": true }, { "keyId": 5, "name": "빈 키" }, { "keyId": 5, "name": "중복" } ],
        "bindings": [
          { "keyId": 0, "app": { "bundleId": "com.adobe.LightroomClassicCC7", "name": "Lightroom Classic" },
            "action": { "type": "menu", "path": ["File", "Export with Preset", "Web 2048"] }, "ledColor": "00E5FF", "futureBinding": 1 },
          { "keyId": 1, "app": { "bundleId": "com.apple.logic10", "name": "Logic Pro" },
            "action": { "type": "keystroke", "key": "b", "modifiers": ["cmd"] }, "ledColor": "FF9A00" },
          { "keyId": 2, "app": { "bundleId": "com.apple.logic10", "name": "Logic Pro" }, "action": null, "ledColor": "FF9A00" },
          { "keyId": 3, "app": { "bundleId": "x" }, "action": { "type": "applescript" }, "ledColor": "FF9A00" }
        ]
      } ]
    }
    """

    private func config() throws -> ClaspConfig {
        let tree = try JSONDecoder().decode(JSONValue.self, from: Data(Self.json.utf8))
        var issues: [String] = []
        return try ClaspConfig.parse(tree, issues: &issues)
    }

    private func draft() throws -> SettingsDraft { try #require(SettingsDraft(config: try config())) }

    @Test func freshDraftHasNoChanges() throws {
        #expect(try !draft().hasChanges)
    }

    @Test func unchangedEditRoundTripsWithoutChange() throws {
        var d = try draft()
        for id in 0..<24 { d.apply(KeyEdit(keyId: id, device: d.work)) }
        #expect(!d.hasChanges)
    }

    @Test func editingNameAndColorMarksChanged() throws {
        var d = try draft()
        var e = KeyEdit(keyId: 0, device: d.work)
        e.name = "  내보내기  "
        e.colorText = "#b0ff00"
        d.apply(e)
        #expect(d.hasChanges)
        #expect(d.work.keyName(forKeyID: 0) == "내보내기")
        #expect(d.work.binding(forKeyID: 0)?.ledColor.hex == "B0FF00")
        // 되돌리면 변경 없음
        d.revert()
        #expect(!d.hasChanges)
        #expect(d.work.keyName(forKeyID: 0) == "Web 내보내기")
    }

    @Test func emptyNameRemovesKeyEntryButBindingStays() throws {
        var d = try draft()
        var e = KeyEdit(keyId: 0, device: d.work)
        e.name = "   "
        d.apply(e)
        #expect(d.work.keyName(forKeyID: 0) == nil)
        #expect(!d.work.keys.contains { $0.keyId == 0 })
        #expect(d.work.binding(forKeyID: 0) != nil)
    }

    @Test func nameForUnboundKeyIsAllowed() throws {
        var d = try draft()
        var e = KeyEdit(keyId: 10, device: d.work)
        e.name = "새 이름"
        d.apply(e)
        #expect(d.work.keyName(forKeyID: 10) == "새 이름")
        #expect(d.work.binding(forKeyID: 10) == nil)
    }

    @Test func deleteBindingKeepsKeyName() throws {
        var d = try draft()
        d.deleteBinding(forKey: 0)
        #expect(d.work.binding(forKeyID: 0) == nil)
        #expect(d.work.keyName(forKeyID: 0) == "Web 내보내기")
        #expect(d.hasChanges)
        // 같은 키를 다시 편집하면 앱이 없는 키 = 바인딩 없음
        let e = KeyEdit(keyId: 0, device: d.work)
        #expect(e.app == nil)
    }

    @Test func clearingAppRemovesBinding() throws {
        var d = try draft()
        var e = KeyEdit(keyId: 1, device: d.work)
        e.app = nil
        d.apply(e)
        #expect(d.work.binding(forKeyID: 1) == nil)
    }

    @Test func newBindingUsesDefaultColorAndNoAction() throws {
        var d = try draft()
        var e = KeyEdit(keyId: 12, device: d.work)
        e.app = AppRef(bundleId: "com.apple.finder", name: "Finder")
        e.colorText = LEDPalette.defaultColor(forApp: "com.apple.finder", existing: d.work.bindings).hex
        d.apply(e)
        let b = try #require(d.work.binding(forKeyID: 12))
        #expect(b.action == nil)
        // 기존 바인딩이 쓰는 00E5FF·FF9A00을 피한 첫 색 = FFFFFF
        #expect(b.ledColor.hex == "FFFFFF")
    }

    @Test func defaultColorSameAppReusesColorOtherwiseUnusedReadableColor() throws {
        let d = try draft()
        #expect(LEDPalette.defaultColor(forApp: "com.apple.logic10", existing: d.work.bindings).hex == "FF9A00")
        #expect(LEDPalette.defaultColor(forApp: "new.app", existing: []).hex == "FFFFFF")
        // 7색을 모두 쓰고 있으면 첫 색
        let all = LEDPalette.readable.enumerated().map {
            KeyBinding(keyId: $0.offset, app: AppRef(bundleId: "a\($0.offset)", name: "a"), action: nil, ledColor: RGB(hex: $0.element.hex)!)
        }
        #expect(LEDPalette.defaultColor(forApp: "z", existing: all).hex == "FFFFFF")
    }

    @Test func actionEditorRoundTripsAndValidates() throws {
        let seq = ActionSpec.keySequence([
            KeyStep(combo: KeyCombo(key: "a", modifiers: [.cmd]), delayMs: nil),
            KeyStep(combo: KeyCombo(key: "e", modifiers: [.option, .cmd]), delayMs: 200),
        ])
        var ed = ActionEditor(action: seq)
        #expect(ed.kind == .keySequence)
        #expect(ed.action == seq)
        ed.steps[1].delayText = "abc"
        #expect(ed.action == nil)
        #expect(ed.blockingProblem != nil)
        ed.steps[1].delayText = "10001"
        #expect(ed.blockingProblem != nil)
        ed.steps[1].delayText = ""
        #expect(ed.blockingProblem == nil)
        // 종류를 바꿨다 돌아와도 입력이 남는다
        ed.kind = .menu
        #expect(ed.action == nil)
        #expect(ed.incompleteNote != nil)
        ed.menuPath = [" File ", "Export"]
        #expect(ed.action == .menu(path: ["File", "Export"]))
        ed.kind = .none
        #expect(ed.action == nil)
        #expect(ed.incompleteNote == nil)
        ed.kind = .keystroke
        #expect(ed.action == nil)
        ed.combo = KeyCombo(key: "b", modifiers: [.cmd])
        #expect(ed.action == .keystroke(KeyCombo(key: "b", modifiers: [.cmd])))
    }

    @Test func menuPathWithBlankStepIsIncomplete() {
        var ed = ActionEditor(action: .menu(path: ["File"]))
        ed.menuPath.append("  ")
        #expect(ed.action == nil)
    }

    @Test func keyEditBlocksInvalidHexOnlyWhenBound() throws {
        let d = try draft()
        var e = KeyEdit(keyId: 0, device: d.work)
        e.colorText = "12345"
        #expect(e.blockingProblem != nil)
        e.app = nil
        #expect(e.blockingProblem == nil)
        // 잘못된 색이 draft로 들어가도 기존 색을 유지한다
        var d2 = d
        var e2 = KeyEdit(keyId: 0, device: d2.work)
        e2.colorText = "zz"
        d2.apply(e2)
        #expect(d2.work.binding(forKeyID: 0)?.ledColor.hex == "00E5FF")
    }

    @Test func hexValidation() {
        #expect(HexColor.parse("00e5ff")?.hex == "00E5FF")
        #expect(HexColor.parse(" #FF9A00 ")?.hex == "FF9A00")
        #expect(HexColor.parse("FF9A0") == nil)
        #expect(HexColor.parse("FF9A000") == nil)
        #expect(HexColor.parse("GG0000") == nil)
        #expect(HexColor.parse("+12345") == nil)
        #expect(HexColor.parse("") == nil)
    }

    @Test func applyOnlyTouchesKeyEditsAndKeepsEverythingElse() throws {
        var current = try config()
        let d0 = try #require(SettingsDraft(config: current))
        var d = d0
        var e = KeyEdit(keyId: 1, device: d.work)
        e.colorText = "FFFFFF"
        d.apply(e)
        d.deleteBinding(forKey: 2)
        // 초안을 만든 뒤 메뉴바 토글이 현재 config를 바꿨다
        current.ui.pressHud = false
        current.pause.paused = true
        let next = try #require(d.applied(to: current))
        #expect(next.ui.pressHud == false)
        #expect(next.pause.paused == true)
        #expect(next.extra == current.extra)
        let dev = try #require(next.activeDevice)
        #expect(dev.binding(forKeyID: 1)?.ledColor.hex == "FFFFFF")
        #expect(dev.binding(forKeyID: 2) == nil)
        // rejected·모르는 필드 보존
        #expect(dev.rejectedBindings.count == 1)
        #expect(dev.extra["futureDevice"] == .string("keep"))
        #expect(dev.binding(forKeyID: 0)?.extra["futureBinding"] == .number(1))
        #expect(dev.keys.first { $0.keyId == 0 }?.extra["futureKey"] == .bool(true))
        #expect(dev.rejectedKeys.count == 1)
        // 저장 JSON에도 남는다
        let tree = next.json
        guard case .object(let root) = tree, case .array(let devices)? = root["devices"], case .object(let dobj) = devices[0],
              case .array(let bindings)? = dobj["bindings"] else { Issue.record("JSON 형태"); return }
        #expect(bindings.count == 3)  // 바인딩 2개(0,1; 키 2는 삭제) + 알 수 없는 type이라 제외된 원본 1개
    }

    @Test func appliedFailsWhenDeviceGone() throws {
        let d = try draft()
        var c = try config()
        c.devices = []
        #expect(d.applied(to: c) == nil)
    }

    @Test func markSavedMakesNewBase() throws {
        var d = try draft()
        d.deleteBinding(forKey: 0)
        #expect(d.hasChanges)
        d.markSaved()
        #expect(!d.hasChanges)
        d.revert()
        #expect(d.work.binding(forKeyID: 0) == nil)
    }

    @Test func cellStates() throws {
        let d = try draft()
        let running: Set<String> = ["com.adobe.LightroomClassicCC7"]
        func cell(_ id: Int, installed: Bool = true) -> CellInfo {
            CellInfo.make(keyId: id, device: d.work, running: running) { _ in installed }
        }
        let c0 = cell(0)
        #expect(c0.kind == .bound && c0.appRunning && c0.ledOn && c0.name == "Web 내보내기")
        #expect(c0.actionText == "메뉴 File › Export with Preset › Web 2048")
        #expect(c0.color?.hex == "00E5FF")
        let c1 = cell(1)
        #expect(c1.kind == .bound && !c1.appRunning && !c1.ledOn)
        let c2 = cell(2)
        #expect(c2.kind == .noAction && !c2.ledOn)
        let c5 = cell(5)
        #expect(c5.kind == .empty && c5.name == "빈 키" && c5.color == nil && !c5.ledOn)
        #expect(cell(7).kind == .empty && cell(7).name == nil)
        // 앱이 실행 중이지만 동작 미지정이면 LED 끔(Q1), 설치 안 됨 표시
        let running2 = CellInfo.make(keyId: 2, device: d.work, running: ["com.apple.logic10"]) { _ in true }
        #expect(running2.appRunning && !running2.ledOn)
        #expect(!cell(1, installed: false).appInstalled)
        #expect(cell(0, installed: false).appInstalled)  // 실행 중이면 설치된 것
    }

    @Test func keyComboRecorder() {
        // kVK_ANSI_B = 11
        #expect(KeyComboRecorder.record(keyCode: 11, command: true, option: false, shift: false, control: false)
                == .combo(KeyCombo(key: "b", modifiers: [.cmd])))
        #expect(KeyComboRecorder.record(keyCode: 14, command: true, option: true, shift: false, control: false)
                == .combo(KeyCombo(key: "e", modifiers: [.cmd, .option])))
        // kVK_Return = 36, kVK_F1 = 122, kVK_Space = 49: 표에 없는 키는 거부
        #expect(KeyComboRecorder.record(keyCode: 36, command: false, option: false, shift: false, control: false) == .unsupported)
        #expect(KeyComboRecorder.record(keyCode: 122, command: false, option: false, shift: false, control: false) == .unsupported)
        #expect(KeyCodeTable.name(forKeyCode: 29) == "0")
    }
}

/// Q2: 키 하나 편집에서 대상 앱 변경(사용자 결정)
struct AppChangeTests {
    private func edit(action: ActionSpec?) -> KeyEdit {
        let binding = KeyBinding(keyId: 1, app: AppRef(bundleId: "com.apple.logic10", name: "Logic Pro"), action: action, ledColor: RGB(hex: "FF9A00")!)
        let device = DeviceConfig(id: "d", driver: "sayodevice-6x4f",
                                  match: DeviceIdentity(vendorID: 32905, productID: 8, manufacturer: nil, product: nil, serial: nil),
                                  keys: [], bindings: [binding])
        return KeyEdit(keyId: 1, device: device)
    }

    @Test func differentAppWithActionNeedsConfirmation() {
        let e = edit(action: .keystroke(KeyCombo(key: "b", modifiers: [.cmd])))
        #expect(e.appChangeClearsAction(to: "com.apple.finder"))
        #expect(!e.appChangeClearsAction(to: "com.apple.logic10"))  // 같은 앱
    }

    @Test func noActionOrNoAppNeedsNoConfirmation() {
        #expect(!edit(action: nil).appChangeClearsAction(to: "com.apple.finder"))
        let empty = KeyEdit(keyId: 3, device: nil)
        #expect(!empty.appChangeClearsAction(to: "com.apple.finder"))
    }

    @Test func confirmedChangeClearsActionOnlyInDraft() {
        var e = edit(action: .menu(path: ["File", "Export"]))
        e.replaceApp(AppRef(bundleId: "com.apple.finder", name: "Finder"), clearAction: true)
        #expect(e.app?.bundleId == "com.apple.finder")
        #expect(e.action.action == nil && e.action.kind == .none)
        // 색은 유지
        #expect(e.colorText == "FF9A00")
        // 취소는 replaceApp을 부르지 않으므로 그대로(모델이 pendingApp만 버림)
        let kept = edit(action: .menu(path: ["File"]))
        #expect(kept.action.action == .menu(path: ["File"]))
    }

    @Test func changeWithoutClearKeepsAction() {
        var e = edit(action: .keystroke(KeyCombo(key: "b", modifiers: [.cmd])))
        e.replaceApp(AppRef(bundleId: "x", name: "X"), clearAction: false)
        #expect(e.action.action != nil)
    }
}
