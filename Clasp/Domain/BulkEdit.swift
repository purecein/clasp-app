//
//  BulkEdit.swift
//  Clasp
//

import ClaspDevice
import Foundation

/// 격자의 칸 배치와 여러 칸 선택 계산(설계 8.2, D8). 순수 계산.
nonisolated enum KeyGridGeometry {
    static let cellWidth: Double = 132
    static let cellHeight: Double = 84
    static let spacing: Double = 8

    /// 행·열(0부터) -> Key ID (KeyLayout의 지그재그 배열을 뒤집은 표)
    static let idAt: [[Int]] = {
        var grid = Array(repeating: Array(repeating: 0, count: KeyLayout.columns), count: KeyLayout.rows)
        for id in 0..<KeyLayout.rows * KeyLayout.columns {
            if let p = KeyLayout.position(ofKeyID: id) { grid[p.row - 1][p.column - 1] = id }
        }
        return grid
    }()

    /// 격자 안쪽 좌표(왼쪽 위 원점)가 가리키는 칸. 칸 사이 간격·바깥은 가장 가까운 칸으로 본다.
    static func keyId(atX x: Double, y: Double) -> Int {
        let column = min(max(Int((x / (cellWidth + spacing)).rounded(.down)), 0), KeyLayout.columns - 1)
        let row = min(max(Int((y / (cellHeight + spacing)).rounded(.down)), 0), KeyLayout.rows - 1)
        return idAt[row][column]
    }

    /// 두 칸을 모서리로 하는 사각형 범위의 Key ID들(화면 배열 기준).
    static func rectangle(from a: Int, to b: Int) -> Set<Int> {
        guard let pa = KeyLayout.position(ofKeyID: a), let pb = KeyLayout.position(ofKeyID: b) else { return [] }
        var keys = Set<Int>()
        for r in min(pa.row, pb.row)...max(pa.row, pb.row) {
            for c in min(pa.column, pb.column)...max(pa.column, pb.column) { keys.insert(idAt[r - 1][c - 1]) }
        }
        return keys
    }

    /// ⌘-클릭: 있으면 빼고 없으면 더한다. 결과가 비면 바꾸지 않는다(선택은 항상 1칸 이상).
    static func toggled(_ selection: Set<Int>, _ keyId: Int) -> Set<Int> {
        var next = selection
        if !next.insert(keyId).inserted { next.remove(keyId) }
        return next.isEmpty ? selection : next
    }
}

/// 일괄 지정 패널이 보여 줄 값. 바인딩이 없는 키의 값은 "없음"으로 센다(다른 값과 섞이면 여러 값).
nonisolated enum BulkValue<T: Equatable>: Equatable {
    case unset
    case same(T)
    case mixed

    static func summarize(_ values: [T?]) -> BulkValue {
        guard let first = values.first else { return .unset }
        guard values.allSatisfy({ $0 == first }) else { return .mixed }
        return first.map { .same($0) } ?? .unset
    }
}

/// 일괄 지정의 입력. nil인 항목은 바꾸지 않는다(키별 원래 값 유지).
nonisolated struct BulkInput: Sendable, Equatable {
    var app: AppRef?
    var color: RGB?
    var effect: LEDEffect? = nil
    var isEmpty: Bool { app == nil && color == nil && effect == nil }
}

/// 일괄 적용 전에 계산하는 결과 미리보기.
nonisolated struct BulkPlan: Sendable, Equatable {
    /// 동작이 있는 선택 키 수(확인 문구 "N개 중 M개에 동작이 지정되어 있습니다"의 M)
    var keysWithAction: Int
    /// Q2: 대상 앱이 다른 bundleId로 바뀌어 동작이 지워질 키
    var clearKeys: [Int]
    /// 앱을 정하지 않고 색만 넣는 경우 바인딩이 없는 키(바인딩은 앱 없이 만들 수 없어 건너뜀)
    var skippedKeys: [Int]
}

nonisolated extension DeviceConfig {
    /// 선택 키의 앱 값(바인딩 없음 = 없음). 앱은 bundleId로 비교한다.
    func bulkApp(forKeys keys: [Int]) -> BulkValue<AppRef> {
        let apps = keys.map { binding(forKeyID: $0)?.app }
        let ids = BulkValue<String>.summarize(apps.map { $0?.bundleId })
        switch ids {
        case .unset: return .unset
        case .mixed: return .mixed
        case .same: return apps.first.flatMap { $0 }.map { .same($0) } ?? .unset
        }
    }

    /// 선택 키의 LED 색 값(HEX, 바인딩 없음 = 없음)
    func bulkColor(forKeys keys: [Int]) -> BulkValue<String> {
        .summarize(keys.map { binding(forKeyID: $0)?.ledColor.hex })
    }

    /// 선택 키에 적용되는 LED 효과 값(바인딩 없음 = 없음)
    func bulkEffect(forKeys keys: [Int]) -> BulkValue<LEDEffect> {
        .summarize(keys.map { binding(forKeyID: $0)?.ledBinding.effectiveEffect })
    }

    func bulkPlan(keys: [Int], input: BulkInput) -> BulkPlan {
        var withAction = 0, clear: [Int] = [], skipped: [Int] = []
        for k in keys.sorted() {
            let b = binding(forKeyID: k)
            if b?.action != nil { withAction += 1 }
            if let app = input.app, let b, b.app.bundleId != app.bundleId, b.action != nil { clear.append(k) }
            if input.app == nil, (input.color != nil || input.effect != nil), b == nil { skipped.append(k) }
        }
        return BulkPlan(keysWithAction: withAction, clearKeys: clear, skippedKeys: skipped)
    }
}
