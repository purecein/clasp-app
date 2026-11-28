//
//  DevMenu.swift
//  Clasp
//

#if DEBUG
import AppKit
import ClaspDevice
import OSLog
import SwiftUI

/// 개발 빌드(DEBUG)에서만 보이는 "개발" 메뉴. 메뉴 구조 덤프는 설정 창의 "앱 메뉴에서 고르기"(제안 ①, P7e)로 대체되어 제거했다.
struct DevMenu: View {
    let coordinator: Coordinator

    var body: some View {
        Group {
            Menu("키 누름 표시 미리보기") {
                Button("실행됨") { coordinator.previewPressHud(.executed) }
                Button("앱 실행 안 됨") { coordinator.previewPressHud(.appNotRunning) }
                Button("앱이 앞에 없음") { coordinator.previewPressHud(.appNotFrontmost) }
                Button("바인딩 없음") { coordinator.previewPressHud(.noBinding) }
                Button("동작 미지정") { coordinator.previewPressHud(.actionUnspecified) }
                Button("실행 실패") { coordinator.previewPressHud(.failed(reason: "메뉴 항목을 찾지 못함")) }
                Divider()
                Button("실행됨 (최전면 앱 창 기준 화면)") {
                    coordinator.previewPressHud(.executed, bundleIdOverride: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
                }
            }
        }
    }
}
#endif
