//
//  PressHUDView.swift
//  Clasp
//

import ClaspDevice
import SwiftUI

/// 키 누름 표시 내용(화면 설계 7절). 360×150, 왼쪽에 6행×4열 격자, 오른쪽에 키 이름·앱·동작·결과.
struct PressHUDView: View {
    let result: KeyPressResult

    /// 바인딩이 없을 때(화면 설계의 "바인딩 없음") 쓰는 기본색 #636366
    private static let defaultAccent = Color(red: 0x63 / 255, green: 0x63 / 255, blue: 0x66 / 255)
    private static let emptyCell = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255)
    private static let gray = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)

    private var accent: Color {
        result.ledColor.map { Color(red: Double($0.red) / 255, green: Double($0.green) / 255, blue: Double($0.blue) / 255) } ?? Self.defaultAccent
    }

    /// 실행됨만 테두리를 진하게(화면 설계: 0.9, 나머지 0.35)
    private var strokeOpacity: Double { result.outcome.isExecuted ? 0.9 : 0.35 }

    private var status: (text: String, color: Color) {
        switch result.outcome {
        case .executed, .appActivated: (result.outcome.label, Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255))
        case .appNotRunning: ("앱 실행 안 됨 · 동작 안 함", Self.gray)
        case .appNotFrontmost: ("앱이 앞에 없음 · 동작 안 함", Color(red: 1, green: 0xD6 / 255, blue: 0x0A / 255))
        case .noBinding: ("바인딩 없음", Self.gray)
        case .actionUnspecified: ("동작 미지정 · 동작 안 함", Self.gray)
        case .failed: (result.outcome.label, Color(red: 1, green: 0x9F / 255, blue: 0x0A / 255))
        }
    }

    var body: some View {
        let position = KeyLayout.position(ofKeyID: result.keyID)
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: PressHUDConfig.cornerRadius)
                .fill(Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x1E / 255).opacity(0.86))
            RoundedRectangle(cornerRadius: PressHUDConfig.cornerRadius)
                .strokeBorder(accent.opacity(strokeOpacity), lineWidth: 2)

            // 6행 × 4열 격자(셀 12×13, 간격 3): 화면 설계의 위치 (22, 26)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(1...KeyLayout.rows, id: \.self) { row in
                    HStack(spacing: 3) {
                        ForEach(1...KeyLayout.columns, id: \.self) { column in
                            RoundedRectangle(cornerRadius: 3)
                                .fill((position?.row == row && position?.column == column) ? accent : Self.emptyCell)
                                .frame(width: 12, height: 13)
                        }
                    }
                }
            }
            .offset(x: 22, y: 26)

            VStack(alignment: .leading, spacing: 4) {
                Text(result.keyName ?? "키 \(result.keyID)")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text(result.appName ?? "—")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color(red: 0xEB / 255, green: 0xEB / 255, blue: 0xF5 / 255))
                    .lineLimit(1)
                Text(result.actionSummary ?? " ")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(red: 0xAE / 255, green: 0xAE / 255, blue: 0xB2 / 255))
                    .lineLimit(1).truncationMode(.middle)
                HStack(spacing: 6) {
                    Circle().fill(status.color).frame(width: 9, height: 9)
                    Text(status.text)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(status.color)
                        .lineLimit(1).truncationMode(.tail)
                }
                .padding(.top, 8)
            }
            .frame(width: 236, alignment: .leading)
            .offset(x: 102, y: 26)
        }
        .frame(width: PressHUDConfig.size.width, height: PressHUDConfig.size.height)
    }
}
