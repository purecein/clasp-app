//
//  LEDColors.swift
//  Clasp
//

import ClaspDevice
import Foundation

/// D10 팔레트 초안 값(실제 장치에서 보고 조정 예정). 값은 설계 문서 D10 표 그대로.
nonisolated struct PaletteColor: Sendable, Equatable, Identifiable {
    var name: String
    var hex: String
    var id: String { hex }
}

nonisolated enum LEDPalette {
    /// "라벨이 잘 보이는 색" 7색
    static let readable: [PaletteColor] = [
        .init(name: "흰색", hex: "FFFFFF"), .init(name: "웜화이트", hex: "FFD8A0"),
        .init(name: "노랑", hex: "FFD000"), .init(name: "앰버", hex: "FF9A00"),
        .init(name: "라임", hex: "B0FF00"), .init(name: "민트", hex: "40FF90"),
        .init(name: "시안", hex: "00E5FF"),
    ]
    /// "그 외(글씨 대비 낮음)" 4색
    static let others: [PaletteColor] = [
        .init(name: "파랑", hex: "0050FF"), .init(name: "빨강", hex: "FF0000"),
        .init(name: "보라", hex: "A000FF"), .init(name: "마젠타", hex: "FF00A0"),
    ]

    /// D5: 바인딩을 만들 때 채울 기본 색. 같은 앱의 다른 키가 있으면 그 색(같은 앱은 같은 계열, D10),
    /// 없으면 "라벨이 잘 보이는 색" 중 이 장치의 다른 바인딩이 아직 쓰지 않는 첫 색(앱마다 다른 계열), 모두 쓰였으면 첫 색.
    static func defaultColor(forApp bundleId: String, existing: [KeyBinding]) -> RGB {
        if let same = existing.first(where: { $0.app.bundleId == bundleId }) { return same.ledColor }
        let used = Set(existing.map(\.ledColor.hex))
        let pick = readable.first { !used.contains($0.hex) } ?? readable[0]
        return RGB(hex: pick.hex) ?? RGB(red: 0xff, green: 0xff, blue: 0xff)
    }
}

/// HEX 입력 검증. "RRGGBB" 또는 "#RRGGBB"(앞뒤 공백 허용)만 받는다. RGB(hex:)는 "+" 같은 부호를 받아들여 따로 검사한다.
nonisolated enum HexColor {
    static func parse(_ text: String) -> RGB? {
        var s = text.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, s.allSatisfy({ $0.isHexDigit && $0.isASCII }) else { return nil }
        return RGB(hex: s)
    }
}
