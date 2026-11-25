//
//  KeyLayout.swift
//  ClaspDevice
//

/// 키 위치(행·열, 1부터).
public struct KeyPosition: Sendable, Equatable {
    public let row: Int
    public let column: Int
}

/// Key ID ↔ 행·열(설계 2장 "Key ID 배열", USB 아이콘이 위쪽인 방향 기준). 6x4F 기준 6행 4열 지그재그.
public enum KeyLayout {
    public static let rows = 6
    public static let columns = 4

    /// 행 1~6, 열 1~4. 0~23 밖이면 nil.
    public static func position(ofKeyID keyID: Int) -> KeyPosition? {
        guard (0..<rows * columns).contains(keyID) else { return nil }
        let row = keyID / columns + 1
        let offset = keyID % columns
        // 홀수 행(행 2, 4, 6)은 오른쪽에서 왼쪽으로 센다
        let column = row % 2 == 1 ? offset + 1 : columns - offset
        return KeyPosition(row: row, column: column)
    }
}
