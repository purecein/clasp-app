//
//  BulkEditTests.swift
//  ClaspTests
//

import ClaspDevice
import Foundation
import Testing
@testable import Clasp

/// 여러 칸 선택 계산, "여러 값" 판단, 일괄 적용, Q2 대상 키 계산. 설정 예시는 SettingsDraftTests와 같은 값.
/// 키 0 Lightroom(메뉴, 00E5FF), 키 1 Logic(⌘B, FF9A00), 키 2 Logic(동작 없음, FF9A00), 키 3 앱 정보만 다른 형식(applescript는 파싱 단계에서 제외).
struct BulkEditTests {
    private func draft() throws -> SettingsDraft {
        let tree = try JSONDecoder().decode(JSONValue.self, from: Data(SettingsDraftTests.json.utf8))
        var issues: [String] = []
        return try #require(SettingsDraft(config: try ClaspConfig.parse(tree, issues: &issues)))
    }

    private let logic = AppRef(bundleId: "com.apple.logic10", name: "Logic Pro")
    private let lightroom = AppRef(bundleId: "com.adobe.LightroomClassicCC7", name: "Lightroom Classic")
    private let capture = AppRef(bundleId: "com.example.capture", name: "Capture")

    // MARK: 선택 범위

    @Test func rectangleFollowsScreenLayout() {
        // 화면 배열(행 1~6, 열 1~4)에서 두 모서리 사이 사각형
        let a = 0, b = 17
        let pa = KeyLayout.position(ofKeyID: a)!, pb = KeyLayout.position(ofKeyID: b)!
        let rect = KeyGridGeometry.rectangle(from: a, to: b)
        let rows = abs(pa.row - pb.row) + 1, cols = abs(pa.column - pb.column) + 1
        #expect(rect.count == rows * cols)
        #expect(rect.contains(a) && rect.contains(b))
        for k in rect {
            let p = KeyLayout.position(ofKeyID: k)!
            #expect((min(pa.row, pb.row)...max(pa.row, pb.row)).contains(p.row))
            #expect((min(pa.column, pb.column)...max(pa.column, pb.column)).contains(p.column))
        }
        #expect(KeyGridGeometry.rectangle(from: 5, to: 5) == [5])
        #expect(KeyGridGeometry.rectangle(from: a, to: b) == KeyGridGeometry.rectangle(from: b, to: a))
    }

    @Test func rectangleOfWholeGridIsAllKeys() {
        let first = KeyGridGeometry.idAt[0][0], last = KeyGridGeometry.idAt[5][3]
        #expect(KeyGridGeometry.rectangle(from: first, to: last) == Set(0..<24))
    }

    @Test func locationMapsToCellsAndClamps() {
        let pitchX = KeyGridGeometry.cellWidth + KeyGridGeometry.spacing
        let pitchY = KeyGridGeometry.cellHeight + KeyGridGeometry.spacing
        #expect(KeyGridGeometry.keyId(atX: 1, y: 1) == KeyGridGeometry.idAt[0][0])
        #expect(KeyGridGeometry.keyId(atX: pitchX + 1, y: 2 * pitchY + 1) == KeyGridGeometry.idAt[2][1])
        #expect(KeyGridGeometry.keyId(atX: -50, y: -50) == KeyGridGeometry.idAt[0][0])
        #expect(KeyGridGeometry.keyId(atX: 9999, y: 9999) == KeyGridGeometry.idAt[5][3])
    }

    @Test func toggleAddsRemovesAndKeepsAtLeastOne() {
        #expect(KeyGridGeometry.toggled([1], 2) == [1, 2])
        #expect(KeyGridGeometry.toggled([1, 2], 2) == [1])
        #expect(KeyGridGeometry.toggled([1], 1) == [1])
    }

    // MARK: 여러 값

    @Test func mixedValueDetection() throws {
        let d = try draft().work
        #expect(d.bulkApp(forKeys: [1, 2]) == .same(logic))
        #expect(d.bulkApp(forKeys: [0, 1]) == .mixed)
        #expect(d.bulkApp(forKeys: [1, 5]) == .mixed)      // 바인딩 없는 키가 섞이면 여러 값
        #expect(d.bulkApp(forKeys: [5, 6]) == .unset)
        #expect(d.bulkColor(forKeys: [1, 2]) == .same("FF9A00"))
        #expect(d.bulkColor(forKeys: [0, 1]) == .mixed)
        #expect(d.bulkColor(forKeys: [5, 6]) == .unset)
    }

    // MARK: 적용

    @Test func appAndColorOntoEmptyKeysCreatesBindingsWithoutAction() throws {
        var d = try draft()
        let color = RGB(hex: "40FF90")!
        d.applyBulk(keys: [5, 6, 7], input: BulkInput(app: capture, color: color), clearActions: false)
        for k in [5, 6, 7] {
            let b = try #require(d.work.binding(forKeyID: k))
            #expect(b.app == capture && b.action == nil && b.ledColor == color)
        }
        #expect(d.hasChanges)
        #expect(d.work.keys == (try draft().work.keys))  // 키 이름은 건드리지 않음
    }

    @Test func appOnlyOntoEmptyKeysUsesDefaultColorRule() throws {
        var d = try draft()
        d.applyBulk(keys: [5, 6], input: BulkInput(app: capture, color: nil), clearActions: false)
        // 같은 앱의 다른 키가 없고 FFFFFF가 안 쓰였으니 첫 색 FFFFFF, 둘째 키는 방금 만든 같은 앱 색을 따른다
        #expect(d.work.binding(forKeyID: 5)?.ledColor.hex == "FFFFFF")
        #expect(d.work.binding(forKeyID: 6)?.ledColor.hex == "FFFFFF")
    }

    @Test func colorOnlyKeepsAppsAndActionsAndSkipsEmptyKeys() throws {
        var d = try draft()
        let input = BulkInput(app: nil, color: RGB(hex: "B0FF00"))
        let plan = d.work.bulkPlan(keys: [0, 1, 5], input: input)
        #expect(plan.clearKeys.isEmpty)
        #expect(plan.skippedKeys == [5])
        d.applyBulk(keys: [0, 1, 5], input: input, clearActions: false)
        #expect(d.work.binding(forKeyID: 0)?.ledColor.hex == "B0FF00")
        #expect(d.work.binding(forKeyID: 0)?.app == lightroom)
        #expect(d.work.binding(forKeyID: 0)?.action != nil)
        #expect(d.work.binding(forKeyID: 1)?.action != nil)
        #expect(d.work.binding(forKeyID: 5) == nil)
    }

    @Test func appOnlyKeepsEachKeysOwnColor() throws {
        var d = try draft()
        d.applyBulk(keys: [0, 2], input: BulkInput(app: capture, color: nil), clearActions: true)
        #expect(d.work.binding(forKeyID: 0)?.ledColor.hex == "00E5FF")
        #expect(d.work.binding(forKeyID: 2)?.ledColor.hex == "FF9A00")
    }

    // MARK: Q2

    @Test func q2TargetsOnlyKeysWithActionAndDifferentApp() throws {
        let d = try draft().work
        // 키 0(Lightroom, 동작), 1(Logic, 동작), 2(Logic, 동작 없음), 5(빈)를 Logic으로
        let plan = d.bulkPlan(keys: [0, 1, 2, 5], input: BulkInput(app: logic, color: nil))
        #expect(plan.clearKeys == [0])          // 키 1은 같은 앱이라 유지, 키 2는 동작 없음
        #expect(plan.keysWithAction == 2)       // 키 0, 1
        #expect(plan.skippedKeys.isEmpty)
    }

    @Test func q2NotTriggeredForSameAppOrColorOnly() throws {
        let d = try draft().work
        #expect(d.bulkPlan(keys: [1, 2], input: BulkInput(app: logic, color: RGB(hex: "FFFFFF"))).clearKeys.isEmpty)
        #expect(d.bulkPlan(keys: [0, 1], input: BulkInput(app: nil, color: RGB(hex: "FFFFFF"))).clearKeys.isEmpty)
        #expect(d.bulkPlan(keys: [2, 5], input: BulkInput(app: capture, color: nil)).clearKeys.isEmpty)  // 동작 없는 키만
    }

    @Test func confirmedClearRemovesActionsOnlyOnTargets() throws {
        var d = try draft()
        d.applyBulk(keys: [0, 1], input: BulkInput(app: logic, color: nil), clearActions: true)
        #expect(d.work.binding(forKeyID: 0)?.app == logic)
        #expect(d.work.binding(forKeyID: 0)?.action == nil)      // 다른 앱으로 바뀐 키는 동작 지움
        #expect(d.work.binding(forKeyID: 1)?.action != nil)      // 같은 앱 키는 유지
        d.revert()                                               // 취소(적용 안 함)와 같은 상태로 되돌릴 수 있음
        #expect(!d.hasChanges)
    }

    @Test func sameAppReapplyKeepsAppNameAndDoesNotChange() throws {
        var d = try draft()
        d.applyBulk(keys: [1, 2], input: BulkInput(app: AppRef(bundleId: "com.apple.logic10", name: "다른 이름"), color: nil), clearActions: false)
        #expect(!d.hasChanges)
    }

    // MARK: LED 효과 (D14, D8)

    @Test func bulkEffectSummarizesSameAndMixed() throws {
        var d = try draft()
        let blink = LEDEffect.blink(speed: .normal, onMs: nil, offMs: nil)
        d.applyBulk(keys: [1, 2], input: BulkInput(app: nil, color: nil, effect: blink), clearActions: false)
        #expect(d.work.bulkEffect(forKeys: [1, 2]) == .same(blink))
        d.applyBulk(keys: [2], input: BulkInput(app: nil, color: nil, effect: .steady), clearActions: false)
        #expect(d.work.bulkEffect(forKeys: [1, 2]) == .mixed)   // 서로 다르면 여러 값
        #expect(d.work.bulkEffect(forKeys: [1, 5]) == .mixed)   // 바인딩 없는 키가 섞이면 여러 값
        #expect(d.work.bulkEffect(forKeys: [5, 6]) == .unset)
    }

    @Test func effectOnlyAppliesToBoundKeysAndLeavesOthers() throws {
        var d = try draft()
        let effect = LEDEffect.blink(speed: .fast, onMs: nil, offMs: nil)
        let before = d.work.binding(forKeyID: 2)?.ledEffect
        let plan = d.work.bulkPlan(keys: [0, 1, 5], input: BulkInput(app: nil, color: nil, effect: effect))
        #expect(plan.clearKeys.isEmpty)
        #expect(plan.skippedKeys == [5])                        // 앱 없이 효과만 넣으면 바인딩 없는 키는 건너뜀
        d.applyBulk(keys: [0, 1, 5], input: BulkInput(app: nil, color: nil, effect: effect), clearActions: false)
        #expect(d.work.binding(forKeyID: 0)?.ledEffect == effect)
        #expect(d.work.binding(forKeyID: 1)?.ledEffect == effect)
        #expect(d.work.binding(forKeyID: 2)?.ledEffect == before)   // 범위 밖 키는 그대로
        #expect(d.work.binding(forKeyID: 5) == nil)
        #expect(d.work.binding(forKeyID: 0)?.app == lightroom)      // 앱·동작은 그대로
        #expect(d.work.binding(forKeyID: 0)?.action != nil)
    }

    @Test func effectOnlyBulkChangesDraftAndSaves() throws {
        var d = try draft()
        let first = LEDEffect.pressFlash(shape: .breathingOnce, trigger: .pressLightUp, speed: .slow, onMs: nil)
        let second = LEDEffect.pressFlash(shape: .blinkOnce, trigger: .pressFadeIn, speed: .fast, onMs: nil)
        d.applyBulk(keys: [0, 1], input: BulkInput(app: nil, color: nil, effect: first), clearActions: false)
        d.applyBulk(keys: [0, 1], input: BulkInput(app: nil, color: nil, effect: second), clearActions: false)
        #expect(d.hasChanges)                                   // 효과만 바뀐 일괄 적용도 저장 가능한 변경
        #expect(d.work.binding(forKeyID: 0)?.ledEffect == second)
        #expect(d.work.binding(forKeyID: 1)?.ledEffect == second)
        #expect(d.work.binding(forKeyID: 0)?.ledColor.hex == "00E5FF")   // 색은 그대로
        #expect(d.work.binding(forKeyID: 1)?.ledColor.hex == "FF9A00")
        d.revert()
        #expect(!d.hasChanges)
    }

    @Test func bulkColorAppliesToAppOpeningKeyButEffectIsPreserved() throws {
        var d = try draft()
        var edit = KeyEdit(keyId: 0, device: d.work)
        let original = LEDEffect.blink(speed: .slow, onMs: nil, offMs: nil)
        edit.effect = LEDEffectEdit(effect: original)
        d.apply(edit)
        edit.action.kind = .activateApp
        d.apply(edit)

        let color = try #require(d.work.binding(forKeyID: 1)?.ledColor)
        let effect = LEDEffect.blink(speed: .fast, onMs: nil, offMs: nil)
        d.applyBulk(keys: [0, 1], input: BulkInput(app: nil, color: color, effect: effect), clearActions: false)
        #expect(d.work.binding(forKeyID: 0)?.action == .activateApp)
        #expect(d.work.binding(forKeyID: 0)?.ledColor == color)
        #expect(d.work.binding(forKeyID: 0)?.ledEffect == original)
        #expect(d.work.binding(forKeyID: 1)?.ledEffect == effect)
    }

    @Test func appAndEffectOntoEmptyKeyCreatesBindingWithEffect() throws {
        var d = try draft()
        let effect = LEDEffect.blink(speed: .slow, onMs: nil, offMs: nil)
        d.applyBulk(keys: [5], input: BulkInput(app: capture, color: nil, effect: effect), clearActions: false)
        let b = try #require(d.work.binding(forKeyID: 5))
        #expect(b.app == capture && b.action == nil)
        #expect(b.ledEffect == effect)
    }

    @Test func q2ClearStillWorksWhenEffectChangesToo() throws {
        var d = try draft()
        let effect = LEDEffect.blink(speed: .normal, onMs: nil, offMs: nil)
        let plan = d.work.bulkPlan(keys: [0, 1], input: BulkInput(app: logic, color: nil, effect: effect))
        #expect(plan.clearKeys == [0])                          // Q2: 다른 앱 + 동작 있는 키 0만
        #expect(plan.keysWithAction == 2)
        d.applyBulk(keys: [0, 1], input: BulkInput(app: logic, color: nil, effect: effect), clearActions: true)
        #expect(d.work.binding(forKeyID: 0)?.app == logic)
        #expect(d.work.binding(forKeyID: 0)?.action == nil)     // 동작은 지워지고
        #expect(d.work.binding(forKeyID: 0)?.ledEffect == effect)   // 효과는 적용
        #expect(d.work.binding(forKeyID: 1)?.action != nil)     // 같은 앱 키의 동작은 유지
        #expect(d.work.binding(forKeyID: 1)?.ledEffect == effect)
    }

    @Test func invalidCustomMsIsBlockingProblem() {
        // SettingsModel.canApplyBulk가 bulkEffect.problem으로 적용을 막는 기준(2a LEDEffectEdit)
        var edit = LEDEffectEdit()
        edit.kind = .blink
        edit.blinkSpeed = .custom
        edit.blinkOnMs = ""
        #expect(edit.problem != nil)
        edit.blinkOnMs = "abc"
        #expect(edit.problem != nil)
        edit.blinkOnMs = "100"
        edit.blinkOffMs = "200"
        #expect(edit.problem == nil)
        #expect(edit.effect == .blink(speed: .custom, onMs: 100, offMs: 200))
    }
}
