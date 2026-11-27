//
//  LoginItem.swift
//  Clasp
//

import ClaspDevice
import Foundation
import Observation
import OSLog
import ServiceManagement

/// SMAppService.Status를 순수 값으로 옮긴 것(표시 문구 계산·테스트용).
enum LoginItemState: Sendable, Equatable {
    case notRegistered
    case enabled
    case requiresApproval
    case notFound

    init(_ status: SMAppService.Status) {
        switch status {
        case .notRegistered: self = .notRegistered
        case .enabled: self = .enabled
        case .requiresApproval: self = .requiresApproval
        case .notFound: self = .notFound
        @unknown default: self = .notFound
        }
    }

    /// 스위치 켬 여부: 등록돼 있으면(승인 대기 포함) 켠 것으로 본다.
    var isOn: Bool { self == .enabled || self == .requiresApproval }

    /// notFound는 등록 전 상태로도 나올 수 있어([미확인], Debug 빌드 실측에서 등록 전에 notFound) 켜 보는 것은 막지 않는다. 실패는 화면·로그에 남는다.
    var canToggle: Bool { true }

    var label: String {
        switch self {
        case .notRegistered: "꺼짐"
        case .enabled: "켜짐"
        case .requiresApproval: "승인 필요: 시스템 설정 > 일반 > 로그인 항목에서 Clasp를 허용하세요"
        case .notFound: "등록 정보를 찾지 못함(등록 전이거나 앱 위치 문제일 수 있음). 켜 보면 결과가 표시됩니다"
        }
    }
}

/// 로그인 시 실행(설계 8.6, D 로그인 실행). macOS 로그인 항목 등록·해제(SMAppService.mainApp)로만 관리하고 설정 파일에 두지 않는다.
/// 앱이 스스로 등록하지 않는다. 화면을 열 때 실제 상태를 읽는다.
@MainActor
@Observable
final class LoginItemModel {
    private(set) var state: LoginItemState
    private(set) var errorMessage: String?

    init() {
        state = LoginItemState(SMAppService.mainApp.status)
    }

    /// 화면을 열 때 실제 등록 상태를 읽는다.
    func refresh() {
        let next = LoginItemState(SMAppService.mainApp.status)
        if next != state { Logger.ui.info("로그인 항목 상태: \(String(describing: next), privacy: .public)") }
        state = next
    }

    func setEnabled(_ on: Bool) {
        let service = SMAppService.mainApp
        do {
            if on {
                try service.register()
            } else {
                try service.unregister()
            }
            errorMessage = nil
            Logger.ui.info("로그인 시 실행 \(on ? "등록" : "해제", privacy: .public) 완료, 상태 \(String(describing: LoginItemState(service.status)), privacy: .public)")
        } catch {
            let ns = error as NSError
            if on, ns.code == kSMErrorAlreadyRegistered {
                errorMessage = nil
            } else {
                errorMessage = "로그인 시 실행 \(on ? "등록" : "해제") 실패: \(error.localizedDescription)"
                Logger.ui.error("로그인 시 실행 \(on ? "등록" : "해제", privacy: .public) 실패: \(ns.domain, privacy: .public) \(ns.code, privacy: .public) \(error.localizedDescription, privacy: .public)")
            }
        }
        state = LoginItemState(service.status)
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
