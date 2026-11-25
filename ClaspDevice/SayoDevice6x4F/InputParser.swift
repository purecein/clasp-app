//
//  InputParser.swift
//  ClaspDevice
//

// 6x4F 키 리포트 해석(순수 Swift, IOKit·UI 무관). 근거: 설계 3장 F2·F3, D3, 5.1 InputParser / 사전 확인 3-1 키 리포트 기록.
//
// 인덱스 기준: FrameCodec(FrameIndex)과 같다. reportID(0x21)를 제외한 63바이트의 [0]부터 센다.
// 키 리포트는 [0] = 0x00 형식이다(기록 `00 4c 23 08 00 ff 00 10 14 14 0e`). 설정 응답은 [0] = 0x12이므로 섞이지 않는다.
// 요청에 대응된 응답(에코, 읽기 응답, Save 응답)은 HIDChannel이 pending으로 먼저 가져가고, 대응되지 않은 프레임만 여기로 온다.

/// 키 리포트 인덱스 상수(reportID 제외 63바이트의 [0] 기준, FrameIndex와 같은 기준). 문서에 기록된 위치만 둔다.
public enum InputIndex {
    /// [0] 키 리포트는 0x00 (기록된 모든 키 리포트)
    public static let header = 0
    /// [4][5][6] 기록된 모든 키 리포트에서 `00 ff 00`
    public static let marker = 4
    /// [7] 리포트 종류 (사전 확인 3-1: "인덱스 7이 종류")
    public static let kind = 7
    /// [8] 종류 `10`, `11`일 때 Key ID (F2). 종류 `15`에서는 usage이고 `13`에서는 수정키 비트로 보이나 Key ID가 아니다
    public static let keyID = 8
    /// [8]까지 읽을 수 있는 최소 길이. 장치에서 오는 프레임은 63바이트지만, 파서는 위 인덱스만 본다
    public static let minimumLength = 9
}

/// 키 리포트 종류([7]). 기록된 값만 둔다.
public enum InputKind {
    /// 누름 직후 오는 리포트. [8]=Key ID (F2, D3)
    public static let press: UInt8 = 0x10
    /// [8]=Key ID. 기록상 키보드 뗌보다 앞에 온다. 누름/뗌 여부는 미확인(F3)이라 D3 방어에서 "한 번의 누름 끝" 신호로만 쓴다
    public static let pressEnd: UInt8 = 0x11
    /// [8]=usage(Key ID 아님). 어느 키의 것인지 기록만으로 확정할 수 없어 상태에 쓰지 않는다
    public static let usageRelease: UInt8 = 0x15
}

/// 장치 키 이벤트(누름).
public struct KeyEvent: Sendable, Equatable {
    public let keyID: Int
    public init(keyID: Int) { self.keyID = keyID }
}

/// 프레임 하나를 해석한 결과(D3 상태와 무관한 순수 분류).
public enum InputReport: Sendable, Equatable {
    /// 종류 `10`, 범위 안 Key ID
    case press(keyID: Int)
    /// 종류 `11`, 범위 안 Key ID
    case pressEnd(keyID: Int)
    /// 종류 `10`/`11`인데 Key ID가 0~23 밖
    case invalidKeyID(kind: UInt8, value: UInt8)
    /// 키 리포트 형식이지만 상태에 쓰지 않는 종류(`15`, `13`, `81` 등)
    case otherKeyReport(kind: UInt8)
    /// 키 리포트로 볼 수 없음(설정 응답 [0]=0x12, 주기 리포트, 짧은 프레임 등)
    case notKeyReport
}

/// `InputParser.process`의 결과.
public enum InputOutcome: Sendable, Equatable {
    case keyDown(KeyEvent)
    /// 같은 키의 `10`이 `11` 없이 연속으로 와서 버림(D3 방어)
    case duplicatePress(keyID: Int)
    case ignored(InputReport)
}

public struct InputParser: Sendable {
    public let keyCount: Int
    /// `10`을 받았고 아직 `11`을 받지 않은 키(D3 방어 상태)
    private var awaitingEnd: Set<Int> = []

    public init(keyCount: Int = 24) {
        self.keyCount = keyCount
    }

    /// D3 방어 상태 초기화(해제·재연결 때).
    public mutating func reset() {
        awaitingEnd.removeAll()
    }

    /// 상태를 쓰지 않는 순수 분류. 기록에서 확인된 위치([0], [4][5][6], [7], [8])만 본다.
    /// [1][2](체크섬으로 보이나 계산식 미확인)와 [3](길이로 보이나 미확인)은 판단에 쓰지 않는다.
    public static func classify(_ frame: [UInt8], keyCount: Int = 24) -> InputReport {
        guard frame.count >= InputIndex.minimumLength,
              frame[InputIndex.header] == 0x00,
              frame[InputIndex.marker] == 0x00, frame[InputIndex.marker + 1] == 0xff, frame[InputIndex.marker + 2] == 0x00
        else { return .notKeyReport }
        let kind = frame[InputIndex.kind]
        switch kind {
        case InputKind.press, InputKind.pressEnd:
            let raw = frame[InputIndex.keyID]
            guard Int(raw) < keyCount else { return .invalidKeyID(kind: kind, value: raw) }
            return kind == InputKind.press ? .press(keyID: Int(raw)) : .pressEnd(keyID: Int(raw))
        default:
            return .otherKeyReport(kind: kind)
        }
    }

    /// 프레임 하나를 처리한다. `10`이면 새 누름일 때만 `.keyDown`, `11`은 그 키의 "누름 끝"으로 기록한다.
    public mutating func process(_ frame: [UInt8]) -> InputOutcome {
        let report = Self.classify(frame, keyCount: keyCount)
        switch report {
        case .press(let keyID):
            if awaitingEnd.insert(keyID).inserted {
                return .keyDown(KeyEvent(keyID: keyID))
            }
            return .duplicatePress(keyID: keyID)
        case .pressEnd(let keyID):
            awaitingEnd.remove(keyID)
            return .ignored(report)
        default:
            return .ignored(report)
        }
    }
}
