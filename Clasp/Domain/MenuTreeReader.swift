//
//  MenuTreeReader.swift
//  Clasp
//

import ApplicationServices

/// AX로 메뉴 트리를 읽는다(제안 ①). 대상 앱을 활성화하지 않는다(D2). 응답 없는 앱에서 AX 타임아웃만큼 막힐 수 있어 메인 밖에서 실행한다.
/// AXUIElement는 이 함수 안에서만 쓰고 Sendable 값(MenuTreeResult)만 돌려준다.
nonisolated enum MenuTreeReader {
    @concurrent
    static func read(pid: pid_t) async -> MenuTreeResult {
        guard AXIsProcessTrusted() else {
            return MenuTreeResult(error: "손쉬운 사용 권한이 없어 메뉴를 읽지 못함")
        }
        return MenuTreeBuilder.build(of: AXMenuNavigator(pid: pid))
    }
}
