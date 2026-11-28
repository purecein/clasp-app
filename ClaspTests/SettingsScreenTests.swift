//
//  SettingsScreenTests.swift
//  ClaspTests
//

import Foundation
import Testing
@testable import Clasp

/// P7s 화면 구조(설계 8.2 v0.25): 사이드바 4항목 화면 전환 + 키 상세 동작/LED 탭 유지. 동작·저장 로직 변화 없음.
@MainActor
struct SettingsScreenTests {
    /// 임시 파일을 쓰는 BindingStore로 만든 Coordinator(실제 설정 파일 건드리지 않음).
    private func makeModel() -> SettingsModel {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "clasp-test-\(UUID().uuidString).json")
        let coordinator = Coordinator(store: BindingStore(fileURL: url))
        return SettingsModel(coordinator: coordinator)
    }

    @Test func defaultsAreKeyLayoutAndActionTab() {
        let model = makeModel()
        #expect(model.screen == .keyLayout)
        #expect(model.selectedTab == .action)
    }

    @Test func sidebarScreensSwitchAndRoundTrip() {
        let model = makeModel()
        model.selectScreen(.appPlugins)
        #expect(model.screen == .appPlugins)
        model.selectScreen(.general)
        #expect(model.screen == .general)
        model.selectScreen(.device)
        #expect(model.screen == .device)
        model.selectScreen(.keyLayout)
        #expect(model.screen == .keyLayout)
    }

    @Test func deviceChooserMapsToDeviceScreen() {
        let model = makeModel()
        model.openDeviceChooser()
        #expect(model.screen == .device)
        model.closeDeviceChooser()
        #expect(model.screen == .keyLayout)
    }

    @Test func generalMapsToGeneralScreen() {
        let model = makeModel()
        model.openGeneral()
        #expect(model.screen == .general)
        model.closeGeneral()
        #expect(model.screen == .keyLayout)
    }

    /// 선택된 장치가 없으면 어느 사이드바 항목이든 장치 화면이 우선(D11 첫 실행).
    @Test func noActiveDeviceForcesDeviceScreen() {
        let model = makeModel()
        model.selectScreen(.general)
        #expect(model.effectiveScreen == .device)
    }

    /// 탭 전환은 마지막 선택을 기억하고, 키 선택·사이드바 이동에도 유지된다.
    @Test func lastOpenedTabIsKept() {
        let model = makeModel()
        model.selectTab(.led)
        #expect(model.selectedTab == .led)
        model.select(3)                       // 다른 키 선택
        #expect(model.selectedTab == .led)
        model.selectScreen(.general)          // 사이드바 이동
        model.selectScreen(.keyLayout)
        #expect(model.selectedTab == .led)
        model.selectTab(.action)
        #expect(model.selectedTab == .action)
    }

    /// 사이드바 이동은 편집본을 버리지 않는다(Q4: 사이드바 이동만으로는 안 묻고 draft 유지).
    @Test func screenChangeDoesNotDropScreenStateOfKeys() {
        let model = makeModel()
        let before = model.selectedKeys
        model.selectScreen(.appPlugins)
        model.selectScreen(.keyLayout)
        #expect(model.selectedKeys == before)
    }
}
