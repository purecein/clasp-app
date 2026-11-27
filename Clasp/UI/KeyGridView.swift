//
//  KeyGridView.swift
//  Clasp
//

import ClaspDevice
import SwiftUI

/// 좌측 6×4 격자(KeyLayout 배열 그대로: 행 1~6, 열 1~4). 칸 구성은 화면 설계 9절.
struct KeyGridView: View {
    let model: SettingsModel

    /// 행·열 -> Key ID (KeyLayout의 지그재그 배열을 뒤집은 표)
    private static let idAt: [[Int]] = {
        var grid = Array(repeating: Array(repeating: 0, count: KeyLayout.columns), count: KeyLayout.rows)
        for id in 0..<KeyLayout.rows * KeyLayout.columns {
            if let p = KeyLayout.position(ofKeyID: id) { grid[p.row - 1][p.column - 1] = id }
        }
        return grid
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(0..<KeyLayout.rows, id: \.self) { r in
                    GridRow {
                        ForEach(0..<KeyLayout.columns, id: \.self) { c in
                            let id = Self.idAt[r][c]
                            KeyCellView(info: model.cell(id), keyId: id,
                                        selected: model.selectedKey == id, found: model.foundKey == id)
                                .onTapGesture { model.select(id) }
                        }
                    }
                }
            }
            Text("키패드의 키를 누르면 해당 칸이 선택됩니다")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct KeyCellView: View {
    let info: CellInfo?
    let keyId: Int
    let selected: Bool
    let found: Bool

    var body: some View {
        let tint = info?.color.map { Color($0) }
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(keyId)").font(.caption2).foregroundStyle(.secondary)
                Text(info?.name ?? "").font(.headline).lineLimit(1)
                Spacer(minLength: 0)
                if let info, info.kind != .empty {
                    Text(info.ledOn ? "LED 켬" : "LED 끔")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(info.ledOn ? Color.green : Color.secondary)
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
            RoundedRectangle(cornerRadius: 2)
                .fill(tint ?? Color.clear)
                .frame(width: 28, height: 4)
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
