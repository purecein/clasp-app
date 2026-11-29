//
//  KeyGridView.swift
//  Clasp
//

import AppKit
import ClaspDevice
import SwiftUI

/// 좌측 6×4 격자(KeyLayout 배열 그대로: 행 1~6, 열 1~4). 칸 구성은 화면 설계 9절.
struct KeyGridView: View {
    let model: SettingsModel

    /// 드래그 중 상태: 시작 칸, ⌘로 시작했는지(기존 선택에 더함), 시작 때의 선택, 시작 칸을 벗어났는지
    @State private var drag: DragState?

    private struct DragState {
        var start: Int
        var additive: Bool
        var base: Set<Int>
        var moved = false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(0..<KeyLayout.rows, id: \.self) { r in
                    GridRow {
                        ForEach(0..<KeyLayout.columns, id: \.self) { c in
                            let id = KeyGridGeometry.idAt[r][c]
                            KeyCellView(info: model.cell(id), keyId: id,
                                        selected: model.selectedKeys.contains(id), found: model.foundKey == id)
                        }
                    }
                }
            }
            .gesture(selectionGesture)
            Text("키패드의 키를 누르면 해당 칸이 선택됩니다 · ⌘-클릭 또는 드래그로 여러 칸 선택")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

extension KeyGridView {
    /// 클릭 = 한 칸, ⌘-클릭 = 추가·제거, 드래그 = 사각형 범위(⌘로 시작하면 기존 선택에 더함).
    fileprivate var selectionGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                let start = KeyGridGeometry.keyId(atX: value.startLocation.x, y: value.startLocation.y)
                let current = KeyGridGeometry.keyId(atX: value.location.x, y: value.location.y)
                var state = drag ?? DragState(start: start, additive: NSEvent.modifierFlags.contains(.command),
                                              base: model.selectedKeys)
                if current != state.start { state.moved = true }
                drag = state
                if state.moved {
                    let rect = KeyGridGeometry.rectangle(from: state.start, to: current)
                    model.setSelection(state.additive ? state.base.union(rect) : rect)
                }
            }
            .onEnded { _ in
                defer { drag = nil }
                guard let state = drag, !state.moved else { return }
                if state.additive {
                    model.setSelection(KeyGridGeometry.toggled(state.base, state.start))
                } else {
                    model.select(state.start)
                }
            }
    }
}

struct KeyCellView: View {
    let info: CellInfo?
    let keyId: Int
    let selected: Bool
    let found: Bool

    private var effectLabel: String? {
        switch info?.effect {
        case .blink: "깜박임"
        case .pressFlash: "누름 반응"
        case .steady, nil: nil
        }
    }

    var body: some View {
        let tint = info?.color.map { Color($0) }
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(keyId)").font(.caption2).foregroundStyle(.secondary)
                Text(info?.name ?? "").font(.headline).lineLimit(1)
                Spacer(minLength: 0)
                if let info, info.kind != .empty {
                    if info.opensApp, info.ledOn, let tint {
                        Circle().fill(tint)
                            .frame(width: 11, height: 11)
                            .background(Circle().fill(tint.opacity(0.25)).frame(width: 18, height: 18))
                            .accessibilityLabel("LED 켬")
                    } else {
                        Text(info.ledOn ? "LED 켬" : "LED 끔")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(info.ledOn ? Color.green : Color.secondary)
                    }
                }
            }
            Spacer(minLength: 0)
            switch info?.kind {
            case .none, .some(.empty):
                Text("비어 있음").font(.caption).foregroundStyle(.tertiary)
            case .some(let kind):
                Text(info?.appName ?? "").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                if info?.appInstalled == false {
                    Text("앱 미설치").font(.caption2).foregroundStyle(.orange).lineLimit(1)
                } else {
                    Text(kind == .noAction ? "동작 미지정" : (info?.actionText ?? ""))
                        .font(.caption).foregroundStyle(kind == .noAction ? .secondary : .primary).lineLimit(1)
                }
            }
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(tint ?? Color.clear)
                    .frame(width: 28, height: 4)
                Spacer(minLength: 0)
                // 효과 이름은 켜짐 유지가 아닐 때만(화면 설계 9절)
                if let effectLabel {
                    Text(effectLabel)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(8)
        .frame(width: 132, height: 84)
        .background(RoundedRectangle(cornerRadius: 10).fill(
            (info?.appRunning == true ? tint?.opacity(0.18) : nil) ?? Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(
            selected ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: selected ? 2.5 : 1))
        .overlay(RoundedRectangle(cornerRadius: 10)
            .stroke(Color.green, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            .opacity(found ? 1 : 0))
        .contentShape(RoundedRectangle(cornerRadius: 10))
    }
}
