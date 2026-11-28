//
//  LEDPreview.swift
//  Clasp
//

import ClaspDevice
import Foundation

/// LED 효과(D14) 이름. 로그·진단용(설계 화면 문자열은 UI가 만든다).
extension LEDEffect {
    var logName: String {
        switch self {
        case .steady: "켜짐 유지"
        case .blink: "계속 깜박임"
        case .pressFlash: "누르면 반응"
        }
    }
}

/// 장치에서 미리보기 중인 키(설계 6.2 ledPreview). 한 번에 한 키.
nonisolated struct LEDPreview: Sendable, Equatable {
    var keyId: Int
    var color: RGB
    /// nil = steady
    var effect: LEDEffect?
    /// 복귀 시각(참고·표시용. 되돌리는 시점은 LEDSynchronizer의 타이머가 정한다)
    var until: Date
}

/// 미리보기 상태 전이(순수). 새 미리보기가 오면 앞의 것을 대체하고 되돌릴 키를 알려 준다.
nonisolated struct LEDPreviewState: Sendable, Equatable {
    private(set) var current: LEDPreview?
    private var serial: UInt64 = 0

    /// 미리보기 시간. 켠 색을 보고 판단하기에 충분하고 오래 남지 않는 길이로 개발 중 정한 값(설계는 "몇 초") [미확인].
    static let duration: Duration = .seconds(3)

    struct Started: Sendable, Equatable {
        /// 이 미리보기의 번호. 타이머가 만료를 알릴 때 쓴다(앞 미리보기의 타이머가 새 것을 끄지 않게).
        var serial: UInt64
        /// 대체된 앞 미리보기의 키(없으면 nil). 같은 키일 수도 있다.
        var replacedKey: Int?
    }

    mutating func start(keyId: Int, color: RGB, effect: LEDEffect? = nil, now: Date, duration: Duration = LEDPreviewState.duration) -> Started {
        let replaced = current?.keyId
        serial &+= 1
        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        current = LEDPreview(keyId: keyId, color: color, effect: effect, until: now.addingTimeInterval(seconds))
        return Started(serial: serial, replacedKey: replaced)
    }

    /// 타이머 만료. 번호가 현재와 같을 때만 끝내고 키를 돌려준다.
    mutating func expire(serial expected: UInt64) -> Int? {
        guard expected == serial, let key = current?.keyId else { return nil }
        current = nil
        return key
    }

    /// 즉시 취소(설정 창 닫힘, 일시 정지, 장치 해제, 종료). 되돌릴 키를 돌려준다. 번호를 올려 남은 타이머를 무효로 한다.
    mutating func cancel() -> Int? {
        let key = current?.keyId
        current = nil
        serial &+= 1
        return key
    }
}

/// 미리보기 시작 가능 여부(순수).
nonisolated enum LEDPreviewPolicy {
    enum Availability: Sendable, Equatable {
        case ready
        case deviceNotReady
        case paused

        var isReady: Bool { self == .ready }
        var message: String? {
            switch self {
            case .ready: nil
            case .deviceNotReady: "장치가 연결되어 있어야 미리보기를 쓸 수 있습니다"
            case .paused: "일시 정지 중에는 LED를 켜지 않으므로 미리보기를 쓸 수 없습니다(Q3)"
            }
        }
    }

    /// 일시 정지(Q3 "LED 전부 끔")가 장치 연결보다 우선하는 안내가 되게 하지 않는다: 연결이 없으면 그 안내를 먼저 한다.
    static func availability(deviceAttached: Bool, paused: Bool) -> Availability {
        guard deviceAttached else { return .deviceNotReady }
        guard !paused else { return .paused }
        return .ready
    }
}
