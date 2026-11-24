//
//  P1bTestMenu.swift
//  Clasp
//

import SwiftUI

/// 메뉴바 "P1b 시험" 하위 메뉴(P1b 임시 UI).
struct P1bTestMenu: View {
    let model: P1bTestModel

    var body: some View {
        Menu("P1b 시험") {
            Text(model.lastResult)
            Divider()
            ForEach(Array(model.items.enumerated()), id: \.offset) { _, item in
                Menu(item.name) {
                    Button("즉시 실행") { model.run(item, delaySeconds: 0) }
                    Button("3초 뒤 실행") { model.run(item, delaySeconds: 3) }
                }
            }
            Divider()
            Menu("메뉴 구조 덤프") {
                ForEach(model.apps) { app in
                    Button("\(app.name) (\(app.bundleId))") { model.dumpMenu(of: app) }
                }
            }
            Button("설정 파일을 Finder에서 보기") { model.revealConfig() }
        }
    }
}
