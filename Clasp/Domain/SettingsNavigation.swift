//
//  SettingsNavigation.swift
//  Clasp
//

/// 설정 창 사이드바 항목(설계 8.2 v0.25). 화면 전환은 이 상태로 한다(새 창·시트 아님).
nonisolated enum SettingsScreen: Sendable, Equatable, CaseIterable {
    case keyLayout   // 키 배치(기본, 8.2)
    case device      // 장치(8.4)
    case appPlugins  // 앱 플러그인(8.5, L4 전에는 빈 화면)
    case general     // 일반(8.6)

    var title: String {
        switch self {
        case .keyLayout: "키 배치"
        case .device: "장치"
        case .appPlugins: "앱 플러그인"
        case .general: "일반"
        }
    }

    /// SF Symbol 이름(이 시스템에 있는 것만. 테스트가 NSImage로 존재를 확인한다)
    var symbolName: String {
        switch self {
        case .keyLayout: "square.grid.3x2"
        case .device: "keyboard"
        case .appPlugins: "puzzlepiece.extension"
        case .general: "gearshape"
        }
    }
}

/// 키 상세(키 하나·여러 키 공통)의 탭(8.2)
nonisolated enum KeyDetailTab: Sendable, Equatable, CaseIterable {
    case action  // 동작(기본)
    case led     // LED

    var title: String {
        switch self {
        case .action: "동작"
        case .led: "LED"
        }
    }
}

/// 설정 창의 화면·탭 선택 상태(순수 값). draft·선택 키는 여기에 두지 않으므로 화면을 오가도 건드리지 않는다(Q4).
nonisolated struct SettingsNavigation: Sendable, Equatable {
    /// 사용자가 고른 사이드바 항목
    private(set) var requested: SettingsScreen = .keyLayout
    /// 마지막으로 연 키 상세 탭. 다른 키를 골라도 유지한다(8.2).
    private(set) var tab: KeyDetailTab = .action

    mutating func select(_ screen: SettingsScreen) { requested = screen }
    mutating func selectTab(_ tab: KeyDetailTab) { self.tab = tab }

    /// 실제로 보이는 화면. 선택된 장치가 없으면 어느 항목을 골랐든 장치 화면이다(D11 첫 실행, 8.4).
    func visible(hasActiveDevice: Bool) -> SettingsScreen {
        hasActiveDevice ? requested : .device
    }
}
