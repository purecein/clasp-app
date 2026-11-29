//
//  SettingsSidebar.swift
//  Clasp
//

import SwiftUI

/// 설정 창 왼쪽 사이드바(설계 8.2, 화면 설계 3·5절). 항목 4개 + 아래에 선택한 장치의 연결·입력 차단 상태와 권한 경고.
/// 상태 문구는 메뉴바 메뉴(8.1)와 같은 출처(MenuBarStatus)를 쓴다.
struct SettingsSidebar: View {
    static let width: CGFloat = 190

    let model: SettingsModel
    let input: MenuBarInput

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(SettingsScreen.allCases, id: \.self) { item($0) }
            Spacer(minLength: 12)
            Divider().padding(.trailing, 8)
            status
        }
        .padding(.top, 12)
        .frame(width: Self.width, alignment: .topLeading)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .underPageBackgroundColor).opacity(0.5))
    }

    private func item(_ screen: SettingsScreen) -> some View {
        let selected = model.screen == screen
        return Button { model.selectScreen(screen) } label: {
            Label(screen.title, systemImage: screen.symbolName)
                .font(.body.weight(selected ? .semibold : .regular))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(selected ? Color.accentColor.opacity(0.16) : Color.clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(input.hasSelection && input.deviceReady ? Color.green : Color.gray).frame(width: 7, height: 7)
                Text(MenuBarStatus.deviceLine(input)).font(.caption.weight(.medium)).lineLimit(2)
            }
            Text(MenuBarStatus.blockingLine(input)).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            if let sub = MenuBarStatus.deviceSubline(input) {
                Text(sub).font(.caption2).foregroundStyle(.secondary)
            }
            if !input.accessibilityTrusted {
                Label("손쉬운 사용 권한 필요", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2).foregroundStyle(.orange).lineLimit(2)
                Button("시스템 설정 열기") { AccessibilityPermission.openSystemSettings() }
                    .buttonStyle(.link).font(.caption2)
            }
        }
        .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
