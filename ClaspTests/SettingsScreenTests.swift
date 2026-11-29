//
//  SettingsScreenTests.swift
//  ClaspTests
//

import AppKit
import ClaspDevice
import Foundation
import Testing
@testable import Clasp

/// P7s 화면 구조(설계 8.2 v0.25): 사이드바 화면 전환, 첫 실행 장치 화면 우선, 탭 유지, 사이드바 이동 뒤 draft 유지.
/// 설정 예시는 SettingsDraftTests.json(설계 6.1 형식). 임시 파일만 쓰고 실제 설정 파일은 건드리지 않는다.
@MainActor
struct SettingsScreenTests {
    private func makeModel(json: String?) throws -> SettingsModel {
        let url = FileManager.default.temporaryDirectory.appending(path: "clasp-test-\(UUID().uuidString).json")
        if let json { try Data(json.utf8).write(to: url) }
        return SettingsModel(coordinator: Coordinator(store: BindingStore(fileURL: url)))
    }

    // MARK: 순수 상태

    @Test func defaultsAreKeyLayoutAndActionTab() {
        let nav = SettingsNavigation()
        #expect(nav.requested == .keyLayout)
        #expect(nav.tab == .action)
        #expect(nav.visible(hasActiveDevice: true) == .keyLayout)
    }

    @Test func everyScreenIsReachable() {
        var nav = SettingsNavigation()
        for screen in SettingsScreen.allCases {
            nav.select(screen)
            #expect(nav.visible(hasActiveDevice: true) == screen)
        }
        #expect(SettingsScreen.allCases == [.keyLayout, .device, .appPlugins, .general])
    }

    /// 선택된 장치가 없으면 어느 항목을 골랐든 장치 화면(D11 첫 실행). 장치가 생기면 고른 항목으로 간다.
    @Test func noActiveDeviceShowsDeviceScreenFirst() {
        var nav = SettingsNavigation()
        #expect(nav.visible(hasActiveDevice: false) == .device)
        nav.select(.general)
        #expect(nav.visible(hasActiveDevice: false) == .device)
        #expect(nav.visible(hasActiveDevice: true) == .general)
    }

    @Test func lastTabIsKept() {
        var nav = SettingsNavigation()
        nav.selectTab(.led)
        nav.select(.general)
        nav.select(.keyLayout)
        #expect(nav.tab == .led)
        nav.selectTab(.action)
        #expect(nav.tab == .action)
    }

    /// 사이드바 아이콘은 이 시스템에 실제로 있는 SF Symbol이어야 한다(square.grid.4x3은 없어서 3x2로 정함).
    @Test func sidebarSymbolsExist() {
        for screen in SettingsScreen.allCases {
            #expect(NSImage(systemSymbolName: screen.symbolName, accessibilityDescription: nil) != nil, "\(screen.symbolName)")
        }
        #expect(SettingsScreen.keyLayout.symbolName == "square.grid.3x2")
    }

    // MARK: 모델 (실제 draft 비교)

    @Test func firstRunWithoutDeviceShowsDeviceScreen() throws {
        let model = try makeModel(json: nil)
        #expect(model.screen == .device)
        model.selectScreen(.keyLayout)
        #expect(model.screen == .device)
    }

    /// 키 배치의 저장 전 편집(키 이름·대상 앱 색)이 사이드바 이동·탭 전환·키 선택 왕복 뒤에도 draft에 그대로 남는다(Q4).
    @Test func draftSurvivesSidebarRoundTrip() throws {
        let model = try makeModel(json: SettingsDraftTests.json)
        model.deviceSwitched()  // 활성 장치의 draft를 새로 만든다
        #expect(model.screen == .keyLayout)
        model.select(0)
        model.edit?.name = "바뀐 이름"
        model.edit?.colorText = "FF0000"
        let before = try #require(model.draft)
        let editBefore = try #require(model.edit)
        #expect(before.hasChanges)

        model.selectTab(.led)
        for screen in [SettingsScreen.device, .appPlugins, .general, .keyLayout] { model.selectScreen(screen) }
        model.selectTab(.action)

        #expect(model.draft == before)
        #expect(model.edit == editBefore)
        #expect(model.hasChanges)
        #expect(model.draft?.work.keyName(forKeyID: 0) == "바뀐 이름")
        #expect(model.draft?.work.binding(forKeyID: 0)?.ledColor.hex == "FF0000")
    }

    /// 마지막으로 연 탭은 다른 키를 골라도 유지되고, 그 키들의 draft 내용도 그대로다.
    @Test func tabStaysWhenSelectingOtherKeys() throws {
        let model = try makeModel(json: SettingsDraftTests.json)
        model.deviceSwitched()
        model.selectTab(.led)
        model.select(1)
        #expect(model.selectedTab == .led)
        model.setSelection([1, 2])  // 여러 키 선택도 같은 탭
        #expect(model.selectedTab == .led)
        model.selectTab(.action)
        model.select(0)
        #expect(model.selectedTab == .action)
        #expect(model.hasChanges == false)
    }

    /// Q1 주황 점: 앱은 있고 동작이 없는 키만.
    @Test func unspecifiedActionDot() throws {
        let model = try makeModel(json: SettingsDraftTests.json)
        model.deviceSwitched()
        model.select(2)
        #expect(model.edit?.actionUnspecified == true)
        model.select(0)
        #expect(model.edit?.actionUnspecified == false)
        model.select(7)  // 바인딩 없는 빈 키
        #expect(model.edit?.actionUnspecified == false)
    }

    @Test func deviceSwitchReturnsToKeyLayout() throws {
        let model = try makeModel(json: SettingsDraftTests.json)
        model.selectScreen(.general)
        model.deviceSwitched()
        #expect(model.screen == .keyLayout)
    }
}
