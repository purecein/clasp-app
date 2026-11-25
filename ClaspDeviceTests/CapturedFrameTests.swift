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
