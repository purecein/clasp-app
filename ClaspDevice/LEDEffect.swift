//
//  LEDEffect.swift
//  ClaspDevice
//

import Foundation

/// LED 효과 속도(설계 D14 속도 설정). 프리셋은 F17의 8ms 단위 값, custom은 ms로 받는다.
public enum LEDEffectSpeed: String, Sendable, Equatable {
    case fast
    case normal
    case slow
    case custom

    /// 프리셋 값(8ms 단위, D14 표): 빠르게 25 / 보통 50 / 느리게 100. custom은 프리셋이 없다.
    public var presetTicks: Int? {
        switch self {
        case .fast: 25
        case .normal: 50
        case .slow: 100
        case .custom: nil
        }
    }

    /// 장치에 쓸 8ms 단위 값(D14 직접 입력): ms를 8로 나눠 반올림하고 1~255로 제한한다.
    /// custom인데 ms가 nil이면 보통(50)으로 쓴다(parse가 발생하지 않게 막는 예외 경로).
    public func ticks(ms: Int?) -> UInt8 {
        let value: Int
        if let presetTicks {
            value = presetTicks
        } else if let ms {
            value = Int((Double(ms) / 8.0).rounded())
        } else {
            value = 50
        }
        return UInt8(min(max(value, 1), 255))
    }
}

/// 누르면 반응하는 모양(설계 D14 반응 모양 표).
public enum LEDEffectShape: String, Sendable, Equatable {
    case blinkOnce
    case breathingOnce
    case fadeIn
    case fadeOut

    /// Light Mode 값(F17): Blink Once 9, Breathing Once 3, Fade In 15, Fade out 14.
    public var lightMode: UInt8 {
        switch self {
        case .blinkOnce: 9
        case .breathingOnce: 3
        case .fadeIn: 15
        case .fadeOut: 14
        }
    }

    /// [25] 켜짐 시간을 쓰는 모양인가. Fade In·Fade out은 켜짐 시간이 아니라 속도 비트([23] 상위)만 써서
    /// 이번 버전은 [25]를 안 건드린다(D14, F17).
    public var usesOnTime: Bool {
        switch self {
        case .blinkOnce, .breathingOnce: true
        case .fadeIn, .fadeOut: false
        }
    }
}

/// 누를 때 선택지. rawValue는 설정 파일에 저장하는 이름이다(설계 6.1).
public enum LEDEffectTrigger: String, Sendable, Equatable {
    case pressLightUp
    case pressFadeIn

    /// Trigger Event 값(D14 v0.26): Release Fade In 4(바로, 기본), Press Fade In 3(서서히).
    public var triggerValue: UInt8 {
        switch self {
        case .pressLightUp: 4
        case .pressFadeIn: 3
        }
    }
}

/// LED 효과 바인딩 속성(설계 D14, 6.1 `ledEffect`). 기본은 켜짐 유지(필드 없으면 steady로 읽는다).
/// 불변식: `onMs`·`offMs`는 speed가 `.custom`일 때만 non-nil(6.1 "custom일 때만", parse가 보장).
public enum LEDEffect: Sendable, Equatable {
    /// 켜짐 유지(기본): Light Mode Static(0), Trigger None(0).
    case steady
    /// 계속 깜박임: 속도로 켜짐·꺼짐 시간([25][26])을 쓴다.
    case blink(speed: LEDEffectSpeed, onMs: Int?, offMs: Int?)
    /// 누르면 반응(장치 방식): 모양·트리거·속도. fadeIn·fadeOut은 speed를 무시한다(D14).
    case pressFlash(shape: LEDEffectShape, trigger: LEDEffectTrigger, speed: LEDEffectSpeed, onMs: Int?)

    /// 장치에 쓸 값(D14 표, F17). 대상 외 바이트(속도 비트 [23] 상위, pressFlash의 [26] 등)는
    /// nil로 패치 시 읽은 값 그대로 둔다(F6).
    public var deviceEffect: DeviceLEDEffect {
        switch self {
        case .steady:
            return .steady
        case .blink(let speed, let onMs, let offMs):
            return DeviceLEDEffect(
                lightMode: 8,  // Blink
                trigger: 0,    // None
                onTime: speed.ticks(ms: onMs),
                offTime: speed.ticks(ms: offMs))
        case .pressFlash(let shape, let trigger, let speed, let onMs):
            return DeviceLEDEffect(
                lightMode: shape.lightMode,
                trigger: trigger.triggerValue,
                onTime: shape.usesOnTime ? speed.ticks(ms: onMs) : nil,  // fadeIn/fadeOut은 [25] 미사용
                offTime: nil)  // 누르면 반응은 켜짐 시간([25])만 쓴다
        }
    }
}
