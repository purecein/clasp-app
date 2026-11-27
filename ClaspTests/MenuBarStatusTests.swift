//
//  MenuBarStatusTests.swift
//  ClaspTests
//

import AppKit
import ClaspDevice
import Testing
@testable import Clasp

/// 메뉴바 아이콘 상태·우선순위·상태 줄, 이벤트 탭 재시도 조건, 로그인 항목 표시(순수 함수).
struct MenuBarStatusTests {
    private func input(_ edit: (inout MenuBarInput) -> Void = { _ in }) -> MenuBarInput {
        var i = MenuBarInput(deviceName: "SayoDevice 6x4F")
        edit(&i)
        return i
    }

    @Test func normal() {
        #expect(MenuBarStatus.icon(input()) == .normal)
        #expect(MenuBarStatus.deviceLine(input()) == "SayoDevice 6x4F 연결됨")
        #expect(MenuBarStatus.blockingLine(input()) == "입력 차단 동작 중")
    }

    @Test func disconnectedAndNoSelection() {
        #expect(MenuBarStatus.icon(input { $0.deviceReady = false }) == .disconnected)
        #expect(MenuBarStatus.deviceLine(input { $0.deviceReady = false }) == "선택한 장치 연결 안 됨")
        #expect(MenuBarStatus.icon(input { $0.hasSelection = false; $0.deviceReady = false }) == .disconnected)
        #expect(MenuBarStatus.deviceLine(input { $0.hasSelection = false }) == "선택된 장치 없음")
    }

    @Test func warningCauses() {
        #expect(MenuBarStatus.icon(input { $0.accessibilityTrusted = false; $0.blocking = .tapCreationFailed }) == .warning)
        #expect(MenuBarStatus.icon(input { $0.accessibilityTrusted = false }) == .warning)
        #expect(MenuBarStatus.icon(input { $0.blocking = .tapCreationFailed }) == .warning)
        #expect(MenuBarStatus.icon(input { $0.blocking = .symbolsMissing }) == .warning)
        #expect(MenuBarStatus.icon(input { $0.writeWarning = true }) == .warning)
        #expect(MenuBarStatus.icon(input { $0.configIssues = true }) == .warning)
        #expect(MenuBarStatus.icon(input { $0.duplicateDevices = true }) == .warning)
        // 입력 차단을 일부러 끈 상태(DEBUG)는 경고가 아니다
        #expect(MenuBarStatus.icon(input { $0.blocking = .off }) == .normal)
    }

    @Test func pausedAlone() {
        #expect(MenuBarStatus.icon(input { $0.paused = true }) == .paused)
    }

    @Test func priorityWarningOverPausedOverDisconnected() {
        #expect(MenuBarStatus.icon(input { $0.paused = true; $0.deviceReady = false }) == .paused)
        #expect(MenuBarStatus.icon(input { $0.paused = true; $0.accessibilityTrusted = false }) == .warning)
        #expect(MenuBarStatus.icon(input { $0.deviceReady = false; $0.writeWarning = true }) == .warning)
        #expect(MenuBarStatus.icon(input { $0.paused = true; $0.deviceReady = false; $0.configIssues = true }) == .warning)
    }

    @Test func blockingLines() {
        #expect(MenuBarStatus.blockingLine(input { $0.accessibilityTrusted = false; $0.blocking = .tapCreationFailed }) == "입력 차단 안 됨: 손쉬운 사용 권한 없음")
        #expect(MenuBarStatus.blockingLine(input { $0.blocking = .tapCreationFailed }) == "입력 차단 안 됨: 이벤트 탭 생성 실패")
        #expect(MenuBarStatus.blockingLine(input { $0.blocking = .off }) == "입력 차단 꺼짐")
    }

    @Test func iconSymbolsExist() {
        for icon in MenuBarIcon.allCases {
            #expect(NSImage(systemSymbolName: icon.symbolName, accessibilityDescription: nil) != nil, "\(icon.symbolName)")
        }
    }

    // MARK: 탭 재시도

    private let denied = PermissionKey(accessibility: false, iohidListenEvent: 2, cgPreflightListen: false)
    private let granted = PermissionKey(accessibility: true, iohidListenEvent: 2, cgPreflightListen: false)

    @Test func retryOnlyWhenPermissionChanged() {
        // 권한 상태가 그대로면(없는 채로) 다시 시도하지 않는다
        #expect(!TapRetryPolicy.shouldAttempt(blockingEnabled: true, status: .tapCreationFailed, current: denied, lastAttempt: denied))
        // 권한이 생기면 시도한다
        #expect(TapRetryPolicy.shouldAttempt(blockingEnabled: true, status: .tapCreationFailed, current: granted, lastAttempt: denied))
        // 허용 상태에서도 실패했다면 같은 상태로는 반복하지 않는다
        #expect(!TapRetryPolicy.shouldAttempt(blockingEnabled: true, status: .tapCreationFailed, current: granted, lastAttempt: granted))
    }

    @Test func noRetryWhenActiveOrSymbolsMissingOrBlockingOff() {
        #expect(!TapRetryPolicy.shouldAttempt(blockingEnabled: true, status: .active, current: granted, lastAttempt: denied))
        #expect(!TapRetryPolicy.shouldAttempt(blockingEnabled: true, status: .symbolsMissing, current: granted, lastAttempt: denied))
        #expect(!TapRetryPolicy.shouldAttempt(blockingEnabled: false, status: .off, current: granted, lastAttempt: denied))
        #expect(TapRetryPolicy.shouldAttempt(blockingEnabled: true, status: .off, current: granted, lastAttempt: nil))
    }

    // MARK: 로그인 항목

    @Test func loginItemPresentation() {
        #expect(!LoginItemState.notRegistered.isOn)
        #expect(LoginItemState.enabled.isOn)
        #expect(LoginItemState.requiresApproval.isOn)
        #expect(LoginItemState.requiresApproval.label.contains("승인 필요"))
        #expect(LoginItemState.notFound.canToggle)
        #expect(LoginItemState.notRegistered.canToggle)
    }
}
