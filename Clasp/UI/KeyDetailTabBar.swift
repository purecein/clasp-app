//
//  KeyDetailTabBar.swift
//  Clasp
//

import SwiftUI

/// 키 상세(키 하나·여러 키 공통)의 탭 줄(설계 8.2): 동작 / LED. 동작이 지정되지 않은 키는 동작 탭 이름 옆에 주황 점(Q1).
/// 고른 탭은 SettingsModel이 기억해 다른 키를 골라도 유지된다.
struct KeyDetailTabBar: View {
    let model: SettingsModel
    /// 동작 탭 이름 옆 주황 점(키 하나 선택일 때 `edit.actionUnspecified`)
    var showsUnspecifiedDot = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(KeyDetailTab.allCases, id: \.self) { tab in
                let selected = model.selectedTab == tab
                Button { model.selectTab(tab) } label: {
                    HStack(spacing: 5) {
                        Text(tab.title).font(.body.weight(selected ? .semibold : .regular))
                        if tab == .action && showsUnspecifiedDot {
                            Circle().fill(Color.orange).frame(width: 7, height: 7)
                                .accessibilityLabel("동작 미지정")
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(selected ? Color.accentColor : Color.clear).frame(height: 2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
        }
        .padding(.horizontal, 16)
    }
}
