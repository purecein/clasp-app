//
//  CapturedFrameTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

// 인덱스 기준: reportID(0x21)를 제외한 63바이트 프레임의 [0]부터(frame[0] == 0x12).
// 데이터 출처: docs/clasp-preflight-report.md 3-1 "추가 확인(Clasp P3 앱 캡처, 2026-11-25)".
// 실제 장치(SayoDevice 6x4F)에서 앱이 받은 응답 63바이트를 로그에서 그대로 복사한 것이다. 고치거나 지어내지 않았다.

private func bytes(_ hex: String) -> [UInt8] {
    hex.split(separator: " ").map { UInt8($0, radix: 16)! }
}

/// hidprobe2.swift seal()을 그대로 옮긴 것(출처: docs/reference/hidprobe2.swift, "캡처로 확인한 체크섬 규칙", F5).
private func hidprobe2Seal(_ f: inout [UInt8]) {
    var lo = 0x21, hi = 0x12
    for i in 3..<63 { if i % 2 == 1 { lo += Int(f[i]) } else { hi += Int(f[i]) } }
    hi += lo >> 8
    f[1] = UInt8(lo & 0xff)
    f[2] = UInt8(hi & 0xff)
}

private enum Captured {
    /// 제품명 읽기 요청(`12 26 1e 04 0c 01`)의 응답. [3]=0x34, UTF-16LE "SayoDevice 6x4F"가 [7]부터.
    static let productNameResponse = bytes("12 8a 23 34 0c 01 00 53 00 61 00 79 00 6f 00 44 00 65 00 76 00 69 00 63 00 65 00 20 00 36 00 78 00 34 00 46 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")
    /// Key ID 20, 섹션 0x11 LED 읽기 응답. [27][28][29] = 12 34 56
    static let led20Response = bytes("12 d3 13 3c 00 11 14 01 00 00 00 26 1b fe 29 08 07 08 07 64 00 00 00 00 01 64 64 12 34 56 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")
    /// 위 프레임에서 인덱스 27~29만 ff 00 00으로 바꿔 앱이 보낸 쓰기 프레임. 장치가 같은 바이트로 에코했다.
    static let led20WrittenFF0000 = bytes("12 6a e0 3c 00 11 14 01 00 00 00 26 1b fe 29 08 07 08 07 64 00 00 00 00 01 64 64 ff 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")
    /// Key ID 20, 섹션 0x10 키 매핑 읽기 응답(읽기만). [28]=0x1b, [36]=0x0e
    static let keyMapping20Response = bytes("12 07 a3 3c 00 10 14 01 00 00 00 26 1b fe 29 08 07 08 07 64 00 00 00 01 00 00 00 00 1b 00 00 00 00 00 00 00 0e 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")
}

struct CapturedFrameTests {
    @Test func capturedFramesAre63Bytes() {
        #expect(Captured.productNameResponse.count == 63)
        #expect(Captured.led20Response.count == 63)
        #expect(Captured.led20WrittenFF0000.count == 63)
        #expect(Captured.keyMapping20Response.count == 63)
    }

    // 실제 응답의 체크섬이 F5 규칙과 맞는다(P3 확인: LED 24건·키 매핑 1건·제품명 1건 모두 일치, 여기에는 4건).
    @Test func capturedFramesSatisfyChecksumRule() {
        for frame in [Captured.productNameResponse, Captured.led20Response, Captured.led20WrittenFF0000, Captured.keyMapping20Response] {
            #expect(FrameCodec.isChecksumValid(frame))
            let expected = FrameCodec.checksum(of: frame)
            #expect(frame[FrameIndex.checksumLow] == UInt8(expected & 0xff))
            #expect(frame[FrameIndex.checksumHigh] == UInt8(expected >> 8))
        }
    }

    @Test func parseConfigResponseSucceedsForCapturedLED() throws {
        let r = try FrameCodec.parseConfigResponse(Captured.led20Response)
        #expect(r.section == 0x11)
        #expect(r.keyID == 20)
        #expect(r.bytes == Captured.led20Response)
    }

    @Test func parseConfigResponseSucceedsForCapturedKeyMapping() throws {
        let r = try FrameCodec.parseConfigResponse(Captured.keyMapping20Response)
        #expect(r.section == 0x10)
        #expect(r.keyID == 20)
    }

    @Test func capturedResponseWithOneByteChangedFailsChecksum() {
        var tampered = Captured.led20Response
        tampered[40] ^= 0x01
        #expect(throws: FrameError.self) { try FrameCodec.parseConfigResponse(tampered) }
    }

    // 캡처 응답의 [27][28][29]를 ff 00 00으로 패치하면 앱이 실제로 보낸(에코된) 프레임과 바이트 단위로 같다.
    @Test func patchLEDReproducesCapturedWrittenFrame() throws {
        let r = try FrameCodec.parseConfigResponse(Captured.led20Response)
        let patched = try FrameCodec.patchLED(r, red: 0xff, green: 0x00, blue: 0x00)
        #expect(patched == Captured.led20WrittenFF0000)
    }

    // 인덱스 기준(reportID 제외 [0]부터): 패치로 바뀌는 바이트는 [1][2](체크섬)와 [27][28][29]뿐이다.
    @Test func patchLEDChangesOnlyIndex1_2_and_27_28_29() throws {
        let r = try FrameCodec.parseConfigResponse(Captured.led20Response)
        let patched = try FrameCodec.patchLED(r, red: 0xff, green: 0x00, blue: 0x00)
        let changed = (0..<FrameConstant.length).filter { patched[$0] != Captured.led20Response[$0] }
        // 12 34 56 -> ff 00 00: 세 바이트 모두 다르다
        #expect(changed == [1, 2, 27, 28, 29])
    }

    @Test func patchLEDRestoresOriginalAndTouchesNoOtherIndex() throws {
        let original = try FrameCodec.parseConfigResponse(Captured.led20Response)
        let written = try FrameCodec.parseConfigResponse(Captured.led20WrittenFF0000)
        // 되돌리기: 쓴 프레임을 바탕으로 12 34 56을 다시 패치하면 원본과 같다(복원 시 에코된 `12 d3 13 ...`).
        let restored = try FrameCodec.patchLED(written, red: 0x12, green: 0x34, blue: 0x56)
        #expect(restored == Captured.led20Response)
        // 허용 인덱스 밖의 모든 바이트가 그대로다.
        let allowed: Set<Int> = [1, 2, 27, 28, 29]
        let patched = try FrameCodec.patchLED(original, red: 0xaa, green: 0xbb, blue: 0xcc)
        for i in 0..<FrameConstant.length where !allowed.contains(i) {
            #expect(patched[i] == Captured.led20Response[i], "인덱스 \(i)")
        }
        #expect(patched[27] == 0xaa && patched[28] == 0xbb && patched[29] == 0xcc)
    }

    @Test func keyUsageReadsIndex28OfCapturedKeyMapping() throws {
        let r = try FrameCodec.parseConfigResponse(Captured.keyMapping20Response)
        #expect(try FrameCodec.keyUsage(of: r) == 0x1b)
        #expect(Captured.keyMapping20Response[36] == 0x0e)  // 사전 확인 3-1: [28]과 [36]이 다를 수 있음, 출력은 [28]
    }

    @Test func ledPatchRejectsCapturedKeyMappingAndKeyUsageRejectsCapturedLED() throws {
        let mapping = try FrameCodec.parseConfigResponse(Captured.keyMapping20Response)
        let led = try FrameCodec.parseConfigResponse(Captured.led20Response)
        #expect(throws: FrameError.wrongSection(expected: 0x11, actual: 0x10)) {
            try FrameCodec.patchLED(mapping, red: 1, green: 2, blue: 3)
        }
        #expect(throws: FrameError.wrongSection(expected: 0x10, actual: 0x11)) {
            try FrameCodec.keyUsage(of: led)
        }
    }

    @Test func productNameResponseContainsUTF16LEName() {
        #expect(FrameCodec.containsProductName(Captured.productNameResponse, name: "SayoDevice 6x4F"))
        #expect(!FrameCodec.containsProductName(Captured.productNameResponse, name: "SayoDevice 6x4G"))
        #expect(!FrameCodec.containsProductName(Captured.led20Response, name: "SayoDevice 6x4F"))
    }

    // 에코: 장치가 쓰기 프레임과 같은 바이트를 돌려줬다.
    @Test func echoOfCapturedWriteIsByteEqual() {
        #expect(FrameCodec.isEcho(sent: Captured.led20WrittenFF0000, received: Captured.led20WrittenFF0000))
        #expect(!FrameCodec.isEcho(sent: Captured.led20WrittenFF0000, received: Captured.led20Response))
    }

    // MARK: P7f 효과 필드 F17 (실측 LED 프레임 + 대상 바이트만 바꾼 변형, F6·F17, F5 체크섬)
    // 출처: 사전 확인 3-1 Key ID 20 LED 응답(실측 `12 d3 13 3c 00 11 14 01 … 01 64 64 12 34 56 …`),
    // 이 파일 `Captured.led20Response`. F17 값표 자체로 프레임을 지어내지 않는다. 변형은 대상 바이트만 바꾼다.

    /// `Captured.led20Response`에서 `mutate`로 **대상 바이트만** 바꾼 응답(섹션·Key ID 유지). 체크섬은 검증하지 않는다.
    private func ledResponse(_ mutate: (inout [UInt8]) -> Void = { _ in }) -> ConfigResponse {
        var f = Captured.led20Response
        mutate(&f)
        return ConfigResponse(section: FrameConstant.sectionLED, keyID: 20, bytes: f)
    }

    /// `out`이 `base`와 `allowed`(체크섬 [1][2] 포함) 밖 인덱스에서 모두 같은지.
    private func expectUnchangedExcept(_ out: [UInt8], _ base: [UInt8], allowed: Set<Int>) {
        for i in 0..<FrameConstant.length where !allowed.contains(i) {
            #expect(out[i] == base[i], "인덱스 \(i)")
        }
    }

    /// hidprobe2 seal() 결과와 같은 체크섬인지(F5).
    private func expectSealedLikeHidprobe2(_ out: [UInt8]) {
        #expect(FrameCodec.isChecksumValid(out))
        var cleared = out
        cleared[1] = 0; cleared[2] = 0
        var expected = cleared
        hidprobe2Seal(&expected)
        #expect(out == expected)
    }

    @Test func d14BlinkPresetsAndCustomValuesPatchCapturedFrame() throws {
        let base = try FrameCodec.parseConfigResponse(Captured.led20Response)
        let examples: [(LEDEffect, UInt8, UInt8)] = [
            (.blink(speed: .fast, onMs: nil, offMs: nil), 25, 25),
            (.blink(speed: .normal, onMs: nil, offMs: nil), 50, 50),
            (.blink(speed: .slow, onMs: nil, offMs: nil), 100, 100),
            (.blink(speed: .custom, onMs: 44, offMs: 41), 6, 5),
            (.blink(speed: .custom, onMs: 1, offMs: 3000), 1, 255),
        ]
        for (effect, on, off) in examples {
            let patched = try FrameCodec.patchLEDAndEffect(base, red: 0xff, green: 0, blue: 0, effect: effect.deviceEffect)
            #expect(Array(patched[23...29]) == [8, 0, on, off, 0xff, 0, 0])
            expectUnchangedExcept(patched, base.bytes, allowed: [1, 2, 23, 24, 25, 26, 27, 28, 29])
            expectSealedLikeHidprobe2(patched)
        }
    }

    @Test func d14PressFlashAllEightCombinationsPreserveUntouchedCapturedBytes() throws {
        let base = try FrameCodec.parseConfigResponse(Captured.led20Response)
        let shapes: [(LEDEffectShape, UInt8, UInt8)] = [
            (.blinkOnce, 9, 50), (.breathingOnce, 3, 50), (.fadeIn, 15, 100), (.fadeOut, 14, 100),
        ]
        let triggers: [(LEDEffectTrigger, UInt8)] = [(.pressLightUp, 4), (.pressFadeIn, 3)]
        for (shape, lightMode, on) in shapes {
            for (trigger, triggerByte) in triggers {
                let effect = LEDEffect.pressFlash(shape: shape, trigger: trigger, speed: .normal, onMs: nil)
                let patched = try FrameCodec.patchLEDAndEffect(base, red: 0x12, green: 0x34, blue: 0x56, effect: effect.deviceEffect)
                #expect(Array(patched[23...29]) == [lightMode, triggerByte, on, 0x64, 0x12, 0x34, 0x56])
                let allowed: Set<Int> = on == 50 ? [1, 2, 23, 24, 25] : [1, 2, 23, 24]
                expectUnchangedExcept(patched, base.bytes, allowed: allowed)
                expectSealedLikeHidprobe2(patched)
            }
        }
    }

    // FrameCodec.ledEffect(of:) — 실측 Key ID 20 프레임으로 효과 필드를 읽는다(F17).
    @Test func ledEffectReadsMeasuredKeyID20Frame() throws {
        let r = try FrameCodec.parseConfigResponse(Captured.led20Response)
        // [24]~[26] = 01 64 64 (사전 확인 3-1, 실측)
        #expect(Captured.led20Response[24] == 0x01 && Captured.led20Response[25] == 0x64 && Captured.led20Response[26] == 0x64)
        let e = try FrameCodec.ledEffect(of: r)
        // [24] Trigger Event = 1(Press Light Up). 실측 [23]=00 → Light Mode Static(0). on=0x64 off=0x64(8ms).
        #expect(e.trigger == 1)
        #expect(e.onTime == 0x64)
        #expect(e.offTime == 0x64)
        // [23] 하위 4비트 Light Mode. 실측 [23]=0x00 → 0. (상위 4비트는 제외)
        #expect(e.lightMode == 0)
        // RGB [27][28][29] 읽기(F7, 실측 12 34 56)
        #expect(Captured.led20Response[27] == 0x12 && Captured.led20Response[28] == 0x34 && Captured.led20Response[29] == 0x56)
    }

    // [23] 하위 4비트 Light Mode vs 상위 비트(속도·Color Mode 등): 읽기는 하위만, 상위는 무시(F17).
    @Test func ledEffectReadsLightModeLowerNibbleOnly() throws {
        func lm(_ byte23: UInt8) throws -> UInt8 {
            try FrameCodec.ledEffect(of: ledResponse { $0[23] = byte23 }).lightMode
        }
        // 실측 [23]=0x00
        #expect(try lm(0x00) == 0)
        // 하위 4비트가 Light Mode
        #expect(try lm(0x01) == 1)   // Indicator 1
        #expect(try lm(0x03) == 3)   // Breathing Once 3
        #expect(try lm(0x08) == 8)   // Blink 8
        #expect(try lm(0x09) == 9)   // Blink Once 9
        #expect(try lm(0x0E) == 14)  // Fade out 14
        #expect(try lm(0x0F) == 15)  // Fade In 15
        // 상위 4비트(속도 등)는 제외
        #expect(try lm(0x10) == 0)
        #expect(try lm(0x80) == 0)
        #expect(try lm(0xF0) == 0)
        #expect(try lm(0xA3) == 3)   // 상위 A 제외, 하위 3
        #expect(try lm(0x58) == 8)   // 상위 5 제외, 하위 8
    }

    // 섹션 0x10(키 매핑)이면 wrongSection. (실측 키 매핑 응답 `Captured.keyMapping20Response`.)
    @Test func ledEffectRejectsKeyMappingSection() throws {
        let mapping = try FrameCodec.parseConfigResponse(Captured.keyMapping20Response)
        #expect(throws: FrameError.wrongSection(expected: 0x11, actual: 0x10)) {
            try FrameCodec.ledEffect(of: mapping)
        }
    }

    // FrameCodec.patchLEDAndEffect(...) — RGB+효과 패치 + 체크섬 재계산, 대상 외 바이트 모두 불변(F6, F17, F5).

    /// steady(Light Mode0 / Trigger0): 대상 외 바이트 불변 + [23] 상위4 보존 + [25][26](nil)보존 + 체크섬 재계산.
    @Test func patchLEDAndEffectSteadyLM0Trigger0KeepsNonTargetsAndReseals() throws {
        let base = try FrameCodec.parseConfigResponse(Captured.led20Response)
        let out = try FrameCodec.patchLEDAndEffect(base, red: 0xff, green: 0x00, blue: 0x00, effect: .steady)
        // steady: Light Mode Static(0), Trigger None(0)
        #expect(out[23] & 0x0f == 0)
        #expect(out[24] == 0)
        // [23] 상위 4비트(속도·Color Mode 등) 읽은 값 그대로
        #expect(out[23] & 0xf0 == Captured.led20Response[23] & 0xf0)
        // [25][26] nil=보존
        #expect(out[25] == Captured.led20Response[25] && out[26] == Captured.led20Response[26])
        // RGB [27][28][29] 패치
        #expect(out[27] == 0xff && out[28] == 0x00 && out[29] == 0x00)
        // 대상 외 모든 바이트 불변. 대상 = 체크섬[1][2] + [23][24] + RGB[27][28][29] (steady, on/off nil이라 [25][26] 제외)
        expectUnchangedExcept(out, Captured.led20Response, allowed: [1, 2, 23, 24, 27, 28, 29])
        // F5 체크섬 재계산(hidprobe2 seal 과 같은 결과)
        expectSealedLikeHidprobe2(out)
    }

    /// steady + RGB 패치로 이미 캡처된 쓰기 프레임과 동일(가능 범위): 실측 쓰기 `led20WrittenFF0000`.
    /// 캡처된 쓰기는 patchLED(RGB만)로 만든 것이라 [24]=1(실측 trigger)을 유지한다. effect trigger=1/LM0 + on/off nil로 같은 바이트를 만든다.
    @Test func patchLEDAndEffectReproducesCapturedWrittenFrame() throws {
        let base = try FrameCodec.parseConfigResponse(Captured.led20Response)
        // 실측 캡처 `led20WrittenFF0000`은 [24]=1 을 유지하며 RGB만 ff0000 으로 바꾼 프레임. steady(trigger0)가 아니라 trigger=1.
        let effect = DeviceLEDEffect(lightMode: 0, trigger: 1, onTime: nil, offTime: nil)
        let out = try FrameCodec.patchLEDAndEffect(base, red: 0xff, green: 0x00, blue: 0x00, effect: effect)
        #expect(out == Captured.led20WrittenFF0000)
        // 대상 외 바이트 불변 + 체크섬
        expectUnchangedExcept(out, Captured.led20Response, allowed: [1, 2, 23, 24, 27, 28, 29])
        expectSealedLikeHidprobe2(out)
    }

    /// blink(Light Mode8 / Trigger0 + 켜짐·꺼짐 시간 [25][26]): 대상만 바꾸고 [23] 상위4 보존 + 체크섬 재계산.
    @Test func patchLEDAndEffectBlinkLM8Trigger0WithOnOffTimes() throws {
        let base = try FrameCodec.parseConfigResponse(Captured.led20Response)
        let effect = DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 50, offTime: 70)
        let out = try FrameCodec.patchLEDAndEffect(base, red: 0x12, green: 0x34, blue: 0x56, effect: effect)
        #expect(out[23] & 0x0f == 8)        // Light Mode Blink 8
        #expect(out[24] == 0)               // Trigger None
        #expect(out[25] == 50)              // 켜짐 시간
        #expect(out[26] == 70)              // 꺼짐 시간
        #expect(out[23] & 0xf0 == Captured.led20Response[23] & 0xf0)  // [23] 상위4 보존
        // RGB 같은 값 재패치
        #expect(out[27] == 0x12 && out[28] == 0x34 && out[29] == 0x56)
        expectUnchangedExcept(out, Captured.led20Response, allowed: [1, 2, 23, 24, 25, 26, 27, 28, 29])
        expectSealedLikeHidprobe2(out)
    }

    /// [23] 하위 4비트만 바꾸고 상위 4비트 보존. 입력은 실측 프레임에서 [23]만 바꾼 변형.
    @Test func patchLEDAndEffectChangesOnlyLightModeLowerNibblePreservingUpper4() throws {
        // 실측 [23]=00 에서 [23]만 0xA5(상위 A·하위 5)로 바꾼 변형
        let base = ledResponse { $0[23] = 0xA5 }
        let effect = DeviceLEDEffect(lightMode: 3, trigger: 0)  // on/off nil 보존
        let out = try FrameCodec.patchLEDAndEffect(base, red: 0x12, green: 0x34, blue: 0x56, effect: effect)
        #expect(out[23] == 0xA3)            // 상위 A 보존, 하위 →3
        #expect(out[23] & 0xf0 == 0xA0)
        #expect(out[23] & 0x0f == 3)
        // [24] trigger, RGB 같은 값. 대상 외(체크섬 포함 외) 불변.
        expectUnchangedExcept(out, base.bytes, allowed: [1, 2, 23, 24, 27, 28, 29])
        expectSealedLikeHidprobe2(out)
    }

    /// [25][26] nil=읽은 값 보존 vs 값=변경. 입력은 실측 프레임([25][26]=0x64 0x64).
    @Test func patchLEDAndEffectOnOffTimeNilPreservesValueSetsOtherwise() throws {
        let base = try FrameCodec.parseConfigResponse(Captured.led20Response)  // [25]=0x64 [26]=0x64
        func patch(_ effect: DeviceLEDEffect) throws -> [UInt8] {
            try FrameCodec.patchLEDAndEffect(base, red: 0x12, green: 0x34, blue: 0x56, effect: effect)
        }
        // nil = 보존
        let preserveBoth = try patch(DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: nil, offTime: nil))
        #expect(preserveBoth[25] == 0x64 && preserveBoth[26] == 0x64)
        // onTime만 값 → [25]변경 [26]보존
        let onOnly = try patch(DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 30, offTime: nil))
        #expect(onOnly[25] == 30 && onOnly[26] == 0x64)
        // offTime만 값 → [25]보존 [26]변경
        let offOnly = try patch(DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: nil, offTime: 90))
        #expect(offOnly[25] == 0x64 && offOnly[26] == 90)
        // 둘 다 값
        let both = try patch(DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: 30, offTime: 90))
        #expect(both[25] == 30 && both[26] == 90)
        // 대상 외 불변 + 체크섬(둘 다 값 경우)
        expectUnchangedExcept(both, Captured.led20Response, allowed: [1, 2, 23, 24, 25, 26, 27, 28, 29])
        expectSealedLikeHidprobe2(both)
    }

    /// RGB 패치([27][28][29]). 대상 외 바이트 전부 불변 + 체크섬.
    @Test func patchLEDAndEffectPatchesRGBOnlyTargetsAndReseals() throws {
        let base = try FrameCodec.parseConfigResponse(Captured.led20Response)
        let out = try FrameCodec.patchLEDAndEffect(base, red: 0xAA, green: 0xBB, blue: 0xCC, effect: .steady)
        #expect(out[27] == 0xAA && out[28] == 0xBB && out[29] == 0xCC)
        // RGB 외 효과 대상도 steady로 설정됨. 나머지 모든 바이트 불변.
        expectUnchangedExcept(out, Captured.led20Response, allowed: [1, 2, 23, 24, 27, 28, 29])
        expectSealedLikeHidprobe2(out)
        // 원본 배열은 바뀌지 않음(값 타입)
        #expect(base.bytes == Captured.led20Response)
    }

    /// 섹션 0x10(키 매핑)이면 wrongSection.
    @Test func patchLEDAndEffectRejectsKeyMappingSection() throws {
        let mapping = try FrameCodec.parseConfigResponse(Captured.keyMapping20Response)
        #expect(throws: FrameError.wrongSection(expected: 0x11, actual: 0x10)) {
            try FrameCodec.patchLEDAndEffect(mapping, red: 1, green: 2, blue: 3, effect: .steady)
        }
    }

    // MARK: 응답 대응(ResponseMatch)

    @Test func configResponseMatchRequiresSectionAndKeyID() {
        let led20 = ResponseMatch.configResponse(section: .led, keyID: 20)
        #expect(led20.test(Captured.led20Response))
        #expect(led20.test(Captured.led20WrittenFF0000))  // 같은 섹션·Key ID이면 값은 상관없다
        #expect(!led20.test(Captured.keyMapping20Response))  // 섹션 0x10
        #expect(!ResponseMatch.configResponse(section: .led, keyID: 19).test(Captured.led20Response))  // 다른 Key ID
        #expect(ResponseMatch.configResponse(section: .keyMapping, keyID: 20).test(Captured.keyMapping20Response))
        #expect(!led20.test(Captured.productNameResponse))
        #expect(!led20.test(Array(Captured.led20Response.dropLast())))
    }

    @Test func productNameMatchAcceptsOnlyFramesWithName() {
        let match = ResponseMatch.productName("SayoDevice 6x4F")
        #expect(match.test(Captured.productNameResponse))
        #expect(!match.test(Captured.led20Response))
        #expect(!match.test(Captured.keyMapping20Response))
    }

    @Test func echoMatchRequiresIdenticalBytes() {
        let match = ResponseMatch.echo(of: Captured.led20WrittenFF0000)
        #expect(match.test(Captured.led20WrittenFF0000))
        #expect(!match.test(Captured.led20Response))
    }
}
