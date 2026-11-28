//
//  MenuPickerView.swift
//  Clasp
//

import SwiftUI

/// 앱 메뉴에서 고르기 시트(제안 ①, 화면 설계 8절). 메뉴 트리를 계층 목록으로 보여 주고 항목을 고르면 경로(제목 배열)를 돌려준다.
struct MenuPickerView: View {
    let model: MenuPickerModel
    let appName: String
    let bundleId: String
    let pick: ([String]) -> Void
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(appName) 메뉴에서 고르기").font(.headline)
            controls
            statusText
            content
            HStack {
                Spacer()
                Button("닫기") { close() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(16)
        .frame(width: 460, height: 520)
        .task { if model.phase == .idle { model.read(bundleId: bundleId) } }
        .onDisappear { model.cancel() }
    }

    private var busy: Bool {
        switch model.phase {
        case .reading, .countdown: true
        default: false
        }
    }

    private var controls: some View {
        HStack {
            Button("다시 읽기") { model.read(bundleId: bundleId) }
                .disabled(model.phase == .reading)
                .help("지금 대상 앱의 메뉴를 다시 읽습니다")
            Button("\(MenuPickerPolicy.delayedReadSeconds)초 뒤 읽기") { model.readAfterDelay(bundleId: bundleId) }
                .disabled(model.phase == .reading)
                .help("누른 뒤 \(MenuPickerPolicy.delayedReadSeconds)초 안에 대상 앱을 앞에 두세요. 앞에 있을 때 메뉴가 더 많이 보일 수 있습니다")
            Spacer()
        }
    }

    @ViewBuilder private var statusText: some View {
        switch model.phase {
        case .idle: EmptyView()
        case .countdown(let n):
            Text("\(n)초 뒤에 읽습니다. 대상 앱을 앞에 두세요").font(.callout).foregroundStyle(.orange)
        case .reading: Text("메뉴를 읽는 중…").font(.callout).foregroundStyle(.secondary)
        case .loaded:
            if let problem = model.problem ?? model.result.error {
                Text(problem).font(.callout).foregroundStyle(.red)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.note ?? "").font(.caption).foregroundStyle(model.targetWasFrontmost ? Color.secondary : Color.orange)
                    if model.result.truncated { Text("항목이 많아 일부만 읽었습니다").font(.caption).foregroundStyle(.orange) }
                    if model.result.readFailures > 0 { Text("하위 메뉴를 읽지 못한 항목이 \(model.result.readFailures)개 있습니다").font(.caption).foregroundStyle(.orange) }
                    Text("하위 메뉴가 없는 항목을 누르면 경로가 들어갑니다. 회색 항목은 고를 수 없고, 비활성 항목은 지금만 꺼져 있을 수 있어 고를 수 있습니다.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        if model.phase == .loaded, model.result.error == nil, model.problem == nil {
            List(model.result.roots, children: \.optionalChildren) { node in
                row(node)
            }
            .listStyle(.bordered)
        } else {
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private func row(_ node: MenuTreeNode) -> some View {
        if node.selectable {
            Button { pick(node.path) } label: {
                HStack {
                    Text(node.title).foregroundStyle(node.enabled ? Color.primary : Color.secondary)
                    if !node.enabled { Text("(지금 비활성)").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    if let s = node.shortcut { Text(s).font(.caption).foregroundStyle(.secondary) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            HStack {
                Text(node.title).foregroundStyle(.secondary)
                if node.children.isEmpty, node.path.count == 1 {
                    Text("(보이는 항목 없음)").font(.caption).foregroundStyle(.tertiary)
                } else if node.children.isEmpty, let reason = node.unselectableReason {
                    Text("(\(reason))").font(.caption).foregroundStyle(.tertiary)
                } else if node.children.isEmpty, node.readFailed {
                    Text("(읽지 못함)").font(.caption).foregroundStyle(.tertiary)
                }
                Spacer()
            }
        }
    }
}
