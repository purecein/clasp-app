//
//  LEDEffectTests.swift
//  ClaspDeviceTests
//

import ClaspDevice
import Testing

/// D14 표 → 장치 값(F17) 변환. 순수 함수만, 장치 쓰지 않음.
struct LEDEffectTests {
    @Test func steadyIsStaticWithNoTrigger() {
        #expect(LEDEffect.steady.deviceEffect == .steady)
        #expect(LEDEffect.steady.deviceEffect.lightMode == 0)
        #expect(LEDEffect.steady.deviceEffect.trigger == 0)
        #expect(LEDEffect.steady.deviceEffect.onTime == nil)
        #expect(LEDEffect.steady.deviceEffect.offTime == nil)
    }

    @Test func blinkUsesBlinkModeAndSpeedTimes() {
        #expect(LEDEffect.blink(speed: .fast, onMs: nil, offMs: nil).deviceEffect
            == DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 25, offTime: 25))
        #expect(LEDEffect.blink(speed: .normal, onMs: nil, offMs: nil).deviceEffect
            == DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 50, offTime: 50))
        #expect(LEDEffect.blink(speed: .slow, onMs: nil, offMs: nil).deviceEffect
            == DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 100, offTime: 100))
        // custom이 아니면 ms는 무시한다(parse가 non-custom에 ms는 nil로 저장하는 불변식)
        #expect(LEDEffect.blink(speed: .fast, onMs: 999, offMs: 1).deviceEffect
            == DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 25, offTime: 25))
    }

    @Test func blinkCustomMsRoundTo8msTicks() {
        #expect(LEDEffect.blink(speed: .custom, onMs: 400, offMs: 800).deviceEffect
            == DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 50, offTime: 100))
        // 41ms → 5.125 → 5 (반올림)
        #expect(LEDEffect.blink(speed: .custom, onMs: 41, offMs: 400).deviceEffect.onTime == 5)
        // 44ms → 5.5 → 6
        #expect(LEDEffect.blink(speed: .custom, onMs: 44, offMs: 400).deviceEffect.onTime == 6)
    }

    @Test func customMsClampedTo1Through255() {
        // 1ms → 0.125 → 0 → 1로 제한
        #expect(LEDEffect.blink(speed: .custom, onMs: 1, offMs: 1).deviceEffect.onTime == 1)
        #expect(LEDEffect.blink(speed: .custom, onMs: 1, offMs: 1).deviceEffect.offTime == 1)
        // 3000ms → 375 → 255로 제한
        #expect(LEDEffect.blink(speed: .custom, onMs: 3000, offMs: 3000).deviceEffect.onTime == 255)
        #expect(LEDEffect.blink(speed: .custom, onMs: 3000, offMs: 3000).deviceEffect.offTime == 255)
    }

    @Test func pressFlashUsesShapeTriggerAndOnTimeOnly() {
        #expect(LEDEffect.pressFlash(shape: .blinkOnce, trigger: .pressLightUp, speed: .normal, onMs: nil).deviceEffect
            == DeviceLEDEffect(lightMode: 9, trigger: 1, onTime: 50, offTime: nil))
        #expect(LEDEffect.pressFlash(shape: .breathingOnce, trigger: .pressFadeIn, speed: .slow, onMs: nil).deviceEffect
            == DeviceLEDEffect(lightMode: 3, trigger: 3, onTime: 100, offTime: nil))
        #expect(LEDEffect.pressFlash(shape: .blinkOnce, trigger: .pressLightUp, speed: .custom, onMs: 400).deviceEffect
            == DeviceLEDEffect(lightMode: 9, trigger: 1, onTime: 50, offTime: nil))
    }

    @Test func fadeInAndFadeOutDoNotUseOnTime() {
        // Fade In·Fade out은 속도 비트([23] 상위)만 써서 [25]를 안 건드린다(D14). speed·onMs를 무시한다.
        #expect(LEDEffect.pressFlash(shape: .fadeIn, trigger: .pressLightUp, speed: .fast, onMs: nil).deviceEffect
            == DeviceLEDEffect(lightMode: 15, trigger: 1, onTime: nil, offTime: nil))
        #expect(LEDEffect.pressFlash(shape: .fadeOut, trigger: .pressFadeIn, speed: .custom, onMs: 400).deviceEffect
            == DeviceLEDEffect(lightMode: 14, trigger: 3, onTime: nil, offTime: nil))
    }

    @Test func presetTicksFollowDesignTable() {
        #expect(LEDEffectSpeed.fast.presetTicks == 25)
        #expect(LEDEffectSpeed.normal.presetTicks == 50)
        #expect(LEDEffectSpeed.slow.presetTicks == 100)
        #expect(LEDEffectSpeed.custom.presetTicks == nil)
    }

    @Test func shapeAndTriggerDeviceValues() {
        #expect(LEDEffectShape.blinkOnce.lightMode == 9)
        #expect(LEDEffectShape.breathingOnce.lightMode == 3)
        #expect(LEDEffectShape.fadeIn.lightMode == 15)
        #expect(LEDEffectShape.fadeOut.lightMode == 14)
        #expect(LEDEffectShape.blinkOnce.usesOnTime)
        #expect(LEDEffectShape.breathingOnce.usesOnTime)
        #expect(!LEDEffectShape.fadeIn.usesOnTime)
        #expect(!LEDEffectShape.fadeOut.usesOnTime)
        #expect(LEDEffectTrigger.pressLightUp.triggerValue == 1)
        #expect(LEDEffectTrigger.pressFadeIn.triggerValue == 3)
    }

    @Test func ticksFallsBackToNormalWhenCustomHasNoMs() {
        // parse가 custom에 ms 없는 것을 막지만, 순수 함수는 보통(50)으로 방어한다.
        #expect(LEDEffectSpeed.custom.ticks(ms: nil) == 50)
    }
}
