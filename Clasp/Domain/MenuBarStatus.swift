//
//  MenuBarStatus.swift
//  Clasp
//

import ClaspDevice

/// 메뉴바 아이콘 상태 4가지(설계 8.1, 화면 설계 1절).
enum MenuBarIcon: Sendable, Equatable, CaseIterable {
    case normal
    case disconnected
    case warning
    case paused

    /// SF Symbols 이름
    var symbolName: String {
        switch self {
        case .normal: "keyboard"
        case .disconnected: "keyboard.badge.ellipsis"
        case .warning: "exclamationmark.triangle"
        case .paused: "pause.circle"
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .normal: "Clasp"
        case .disconnected: "Clasp: 장치 미연결"
        case .warning: "Clasp: 경고"
        case .paused: "Clasp: 일시 정지"
        }
    }
}

/// 메뉴·아이콘이 읽는 상태 스냅샷(순수 값). 계산은 MenuBarStatus의 순수 함수가 한다.
struct MenuBarInput: Sendable, Equatable {
    /// 선택된(저장된) 장치가 있는가
    var hasSelection = true
    /// 장치 표시 이름(제품명). 모르면 nil
    var deviceName: String?
    /// 선택한 장치가 연결돼 있고 응답 확인까지 끝남(.ready)
    var deviceReady = true
    var accessibilityTrusted = true
    var blocking: EventSuppressor.Status = .active
    var paused = false
    /// 쓰기 에코 실패 경고(7장)
    var writeWarning = false
    /// 설정 파일 문제(손상 백업, 제외한 항목, 저장 실패 등)
    var configIssues = false
    /// 같은 식별 정보의 장치가 2대 이상(7장: 메뉴바 경고)
    var duplicateDevices = false
}

/// 메뉴바 아이콘·상태 줄 계산(순수 함수).
///
/// 아이콘 우선순위(겹칠 때, 위가 이김): 경고 > 일시 정지 > 장치 미연결 > 평상시.
///  - 경고가 가장 위: 권한이 없거나 입력 차단이 안 되는 상태는 일시 정지·미연결과 관계없이 사용자가 고쳐야 하기 때문이다.
///  - 경고로 보는 것(7장): 손쉬운 사용 권한 없음, 이벤트 탭 생성 실패·비공개 심볼 없음(입력 차단이 안 됨),
///    쓰기 에코 실패(재시도 뒤에도), 설정 파일 문제, 같은 식별 장치 2대 이상.
///    입력 차단을 일부러 끈 상태(.off, DEBUG에서만 가능)는 경고로 보지 않는다.
///  - 장치 미연결: 선택한 장치가 없거나(선택된 장치 없음) 연결·응답 확인이 안 된 상태.
enum MenuBarStatus {
    static func hasWarning(_ input: MenuBarInput) -> Bool {
        !input.accessibilityTrusted
            || input.blocking == .tapCreationFailed
            || input.blocking == .symbolsMissing
            || input.writeWarning
            || input.configIssues
            || input.duplicateDevices
    }

    static func icon(_ input: MenuBarInput) -> MenuBarIcon {
        if hasWarning(input) { return .warning }
        if input.paused { return .paused }
        if !input.hasSelection || !input.deviceReady { return .disconnected }
        return .normal
    }

    /// 장치 이름과 연결 상태(화면 설계 1절 A·B)
    static func deviceLine(_ input: MenuBarInput) -> String {
        guard input.hasSelection else { return "선택된 장치 없음" }
        guard input.deviceReady else { return "선택한 장치 연결 안 됨" }
        return (input.deviceName ?? "장치") + " 연결됨"
    }

    /// 입력 차단 상태 줄
    static func blockingLine(_ input: MenuBarInput) -> String {
        switch input.blocking {
        case .active: "입력 차단 동작 중"
        case .off: "입력 차단 꺼짐"
        case .tapCreationFailed:
            input.accessibilityTrusted ? "입력 차단 안 됨: 이벤트 탭 생성 실패" : "입력 차단 안 됨: 손쉬운 사용 권한 없음"
        case .symbolsMissing: "입력 차단 안 됨: 시스템 기능을 찾지 못함"
        }
    }

    /// 장치 줄 아래 보조 줄(미연결일 때 안내)
    static func deviceSubline(_ input: MenuBarInput) -> String? {
        guard !input.hasSelection || !input.deviceReady else { return nil }
        return "키 입력·LED 제어 없음"
    }
}

/// 이벤트 탭 재시도 조건(설계 7장 "권한이 생기면 재실행 없이 탭을 만든다", N2 폴링 없음).
/// 탭 생성 결과는 권한 상태에만 달라지므로, 마지막 시도 때와 권한 상태가 같으면 다시 시도하지 않는다.
struct PermissionKey: Sendable, Equatable {
    var accessibility: Bool
    var iohidListenEvent: UInt32
    var cgPreflightListen: Bool
}

enum TapRetryPolicy {
    static func shouldAttempt(blockingEnabled: Bool, status: EventSuppressor.Status,
                              current: PermissionKey, lastAttempt: PermissionKey?) -> Bool {
        guard blockingEnabled else { return false }
        switch status {
        case .active, .symbolsMissing: return false  // 이미 동작 중 / 권한과 무관한 실패
        case .off, .tapCreationFailed: break
        }
        guard let lastAttempt else { return true }
        return lastAttempt != current
    }
}
