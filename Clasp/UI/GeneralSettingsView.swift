//
//  GeneralSettingsView.swift
//  Clasp
//

import SwiftUI

/// 일반 설정 화면(설계 8.6, 화면 설계 6-1절). 설정 창 안에서 키 편집 화면을 대신한다.
/// 저장 버튼 없이 바꾸는 즉시 반영·저장한다(Q4는 키 편집 화면에만 적용).
struct GeneralSettingsView: View {
    let coordinator: Coordinator
    let settings: SettingsModel
    @State private var login = LoginItemModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("일반").font(.title3.bold())
                    Text("바꾸는 즉시 반영됩니다").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("키 편집으로 돌아가기") { settings.closeGeneral() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(24)

            if !coordinator.canSaveConfig {
                Text("설정 파일 보호 중이라 저장할 수 없습니다").font(.callout).foregroundStyle(.red)
                    .padding(.horizontal, 24).padding(.bottom, 8)
            }

            row(title: "키 누름 표시",
                detail: "키를 누르면 화면 가운데에 누른 키를 표시합니다 (D13). 메뉴바 메뉴에도 같은 항목이 있습니다",
                isOn: Binding(get: { coordinator.config.ui.pressHud },
                              set: { coordinator.setPressHudEnabled($0) }))
            Divider().padding(.horizontal, 24)

            VStack(alignment: .leading, spacing: 4) {
                row(title: "로그인 시 실행",
                    detail: "Mac에 로그인하면 Clasp를 자동으로 실행합니다. 처음에는 꺼져 있습니다",
                    isOn: Binding(get: { login.state.isOn }, set: { login.setEnabled($0) }),
                    enabled: login.state.canToggle)
                HStack {
                    Text("상태: " + login.state.label).font(.caption).foregroundStyle(login.state == .requiresApproval ? .orange : .secondary)
                    if login.state == .requiresApproval {
                        Button("로그인 항목 열기") { login.openSystemSettings() }.buttonStyle(.link).font(.caption)
                    }
                }
                .padding(.horizontal, 24)
                if let message = login.errorMessage {
                    Text(message).font(.caption).foregroundStyle(.red).padding(.horizontal, 24)
                }
            }
            Divider().padding(.horizontal, 24)

            row(title: "다시 실행할 때 일시 정지 상태 이어가기",
                detail: "일시 정지한 채로 종료했다면 다시 실행해도 일시 정지 상태로 시작합니다",
                isOn: Binding(get: { coordinator.config.pause.keepOnRelaunch },
                              set: { coordinator.setKeepPauseOnRelaunch($0) }))
            Spacer(minLength: 0)
        }
        .frame(minWidth: 960, minHeight: SettingsView.minBodyHeight + 90, alignment: .topLeading)
        .onAppear { login.refresh() }  // 화면을 열 때 실제 등록 상태를 읽는다
    }

    private func row(title: String, detail: String, isOn: Binding<Bool>, enabled: Bool = true) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch).disabled(!enabled)
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
    }
}
