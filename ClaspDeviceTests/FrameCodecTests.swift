//
//  FrameCodecTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

// 인덱스 기준: reportID(0x21)를 제외한 63바이트 프레임의 [0]부터(frame[0] == 0x12).
// 테스트 데이터는 사전 확인 문서(docs/clasp-preflight-report.md)와 docs/reference/hidprobe2.swift에
// 기록된 바이트만 쓴다. 63바이트가 기록되지 않은 응답 프레임(키 매핑·LED 응답, 제품명 응답)은
// 데이터가 없어 해당 기능의 성공 경로 테스트를 만들지 않았다(docs/progress.md P2 표 참고).

/// hidprobe2.swift의 seal()을 그대로 옮긴 것(출처: docs/reference/hidprobe2.swift, "캡처로 확인한 체크섬 규칙").
private func hidprobe2Seal(_ f: inout [UInt8]) {
    var lo = 0x21, hi = 0x12
    for i in 3..<63 { if i % 2 == 1 { lo += Int(f[i]) } else { hi += Int(f[i]) } }
    hi += lo >> 8
    f[1] = UInt8(lo & 0xff)
    f[2] = UInt8(hi & 0xff)
}

/// hidprobe2.swift readKey/readSec의 요청 구성을 그대로 옮긴 것
/// (f[0]=0x12; f[3]=0x04; f[5]=섹션; f[6]=Key ID; seal; 나머지 0).
private func hidprobe2ReadRequest(section: UInt8, keyID: UInt8) -> [UInt8] {
    var f = [UInt8](repeating: 0, count: 63)
    f[0] = 0x12; f[3] = 0x04; f[5] = section; f[6] = keyID
    hidprobe2Seal(&f)
    return f
}

/// hidprobe2.swift ledsave/write의 Save 프레임 구성(앞 9바이트 `12 ca 84 06 00 0d 00 96 72`, 나머지 0).
private func hidprobe2SaveFrame() -> [UInt8] {
    var save = [UInt8](repeating: 0, count: 63)
    save.replaceSubrange(0..<9, with: [0x12, 0xca, 0x84, 0x06, 0x00, 0x0d, 0x00, 0x96, 0x72])
    return save
}

struct FrameCodecTests {
    // 출처: 사전 확인 2-4 "Save 클릭 시 `12 ca 84 06 00 0d 00 96 72`(이후 0)", 프레임 길이 63(2-2).
    @Test func saveFrameIs63BytesWithPrefixThenZeros() {
        let f = FrameCodec.saveFrame
        #expect(f.count == 63)
        #expect(Array(f[0..<9]) == [0x12, 0xca, 0x84, 0x06, 0x00, 0x0d, 0x00, 0x96, 0x72])
        #expect(f[9...].allSatisfy { $0 == 0 })
        #expect(f == hidprobe2SaveFrame())
    }

    // 출처: 사전 확인 2-4의 Save 프레임 [1][2] = ca 84(기록값)를 체크섬 규칙(F5)이 재현하는지.
    @Test func checksumOfSaveFrameMatchesRecordedCa84() {
        let f = FrameCodec.saveFrame
        let c = FrameCodec.checksum(of: f)
        #expect(UInt8(c & 0xff) == 0xca)       // [1]
        #expect(UInt8(c >> 8) == 0x84)         // [2]
        #expect(FrameCodec.isChecksumValid(f))
    }

    // 출처: 설계 F11 / 사전 확인 2-5 "요청 `12 26 1e 04 0c 01`" 의 [1][2] = 26 1e 를 규칙이 재현하는지.
    @Test func productNameRequestChecksumMatchesRecorded261e() {
        let f = FrameCodec.productNameRequest
        #expect(f.count == 63)
        #expect(Array(f[0..<6]) == [0x12, 0x26, 0x1e, 0x04, 0x0c, 0x01])
        #expect(f[6...].allSatisfy { $0 == 0 })
        #expect(FrameCodec.isChecksumValid(f))
    }

    // 출처: hidprobe2.swift seal()과 같은 결과인지. 입력은 hidprobe2가 만드는 읽기 요청(섹션 0x10/0x11, Key ID 0~23)과 Save 프레임.
    @Test func checksumEqualsHidprobe2SealForReadRequestsAndSave() {
        var inputs: [[UInt8]] = [hidprobe2SaveFrame(), FrameCodec.productNameRequest]
        for section: UInt8 in [0x10, 0x11] {
            for key: UInt8 in 0..<24 {
                var f = [UInt8](repeating: 0, count: 63)
                f[0] = 0x12; f[3] = 0x04; f[5] = section; f[6] = key
                inputs.append(f)
            }
        }
        for input in inputs {
            var expected = input
            hidprobe2Seal(&expected)
            let sealed = try? FrameCodec.sealed(input)
            #expect(sealed == expected)
        }
    }

    // 출처: 사전 확인 2-3 "응답 ... 요청은 `12 <cs1> <cs2> 04 00 10 <N>`(인덱스 5=0x10, 인덱스 6=N)", 2-2 LED `00 11 <KeyID>`, hidprobe2 readKey/readSec.
    @Test func readRequestLayoutAndMatchesHidprobe2() {
        for (section, code): (FrameSection, UInt8) in [(.keyMapping, 0x10), (.led, 0x11)] {
            for key: UInt8 in 0..<24 {
                let f = FrameCodec.readRequest(section: section, keyID: key)
                #expect(f.count == 63)
                #expect(f[0] == 0x12)
                #expect(f[3] == 0x04)
                #expect(f[4] == 0x00)
                #expect(f[5] == code)
                #expect(f[6] == key)
                #expect(f[7...].allSatisfy { $0 == 0 })
                #expect(f == hidprobe2ReadRequest(section: code, keyID: key))
                #expect(FrameCodec.isChecksumValid(f))
            }
        }
    }

    // 출처: hidprobe2 seal()을 쓰는 읽기 요청 프레임([6]만 변경)에서 한 바이트를 바꾸면 검증이 실패해야 함.
    @Test func tamperedFrameFailsChecksumValidation() {
        var f = FrameCodec.saveFrame
        f[7] = 0x97   // Save 프레임 [7] 0x96 -> 0x97
        #expect(!FrameCodec.isChecksumValid(f))
        #expect(!FrameCodec.isChecksumValid(Array(FrameCodec.saveFrame.dropLast())))
    }

    // 출처: 설계 F4 "응답 [0]=0x12, [3]=0x3c". 읽기 요청(기록된 구성, [3]=0x04)은 응답으로 받아들이면 안 된다.
    @Test func parseRejectsRequestKindAtIndex3() {
        let req = FrameCodec.readRequest(section: .led, keyID: 20)
        #expect(throws: FrameError.invalidKind(0x04)) { try FrameCodec.parseConfigResponse(req) }
    }

    // 출처: 설계 7장 오류 처리(길이·헤더 불일치는 오류). 입력은 Save 프레임(기록)을 변형.
    @Test func parseRejectsWrongLengthAndHeader() {
        let save = FrameCodec.saveFrame
        #expect(throws: FrameError.invalidLength(62)) {
            try FrameCodec.parseConfigResponse(Array(save.dropLast()))
        }
        var bad = save
        bad[0] = 0x13
        #expect(throws: FrameError.invalidHeader(0x13)) { try FrameCodec.parseConfigResponse(bad) }
    }

    // 출처: 섹션 검사는 [5]만 본다(2-2 LED = 0x11, 2-3 키 매핑 = 0x10). 입력은 기록된 읽기 요청 구성 바이트.
    @Test func ledPatchRejectsKeyMappingSection() {
        let bytes = FrameCodec.readRequest(section: .keyMapping, keyID: 20)
        let r = ConfigResponse(section: 0x10, keyID: 20, bytes: bytes)
        #expect(throws: FrameError.wrongSection(expected: 0x11, actual: 0x10)) {
            try FrameCodec.patchLED(r, red: 0xff, green: 0, blue: 0)
        }
    }

    @Test func keyUsageRejectsLEDSection() {
        let bytes = FrameCodec.readRequest(section: .led, keyID: 20)
        let r = ConfigResponse(section: 0x11, keyID: 20, bytes: bytes)
        #expect(throws: FrameError.wrongSection(expected: 0x10, actual: 0x11)) {
            try FrameCodec.keyUsage(of: r)
        }
    }

    // 출처: 사전 확인 2-5 "바이트가 같은 입력 리포트(에코)", hidprobe2 `inbox.contains(f)`.
    @Test func echoRequiresByteEquality() {
        let save = FrameCodec.saveFrame
        #expect(FrameCodec.isEcho(sent: save, received: save))
        var other = save
        other[62] = 1
        #expect(!FrameCodec.isEcho(sent: save, received: other))
        #expect(!FrameCodec.isEcho(sent: save, received: Array(save.dropLast())))
    }

    // 출처: 사전 확인 2-4 "Save 전송 뒤 `12 32 12 04 00 0d` 응답". Save 요청 프레임([1]=ca)은 응답이 아니다.
    // (응답 63바이트 전체는 기록이 없어 양성 테스트 없음)
    @Test func saveRequestFrameIsNotSaveResponse() {
        #expect(!FrameCodec.isSaveResponse(FrameCodec.saveFrame))
    }

    // 출처: 사전 확인 2-5 (4). Save 프레임에는 제품명이 없다는 음성 확인. (응답 프레임 양성 테스트 없음)
    @Test func productNameNotFoundInSaveFrame() {
        #expect(!FrameCodec.containsProductName(FrameCodec.saveFrame, name: "SayoDevice 6x4F"))
    }

    // 출처: hidprobe2 콜백 "reportID == 33 && bytes.count == 64, p = bytes.dropFirst()" / 사전 확인 3-1 "콜백 버퍼는 첫 바이트가 reportID(0x21)이고 총 64바이트".
    @Test func stripReportIDReturns63ByteFrame() throws {
        let buffer = [UInt8(0x21)] + FrameCodec.saveFrame
        #expect(buffer.count == 64)
        #expect(try FrameCodec.stripReportID(buffer) == FrameCodec.saveFrame)
        #expect(throws: FrameError.invalidLength(63)) { try FrameCodec.stripReportID(FrameCodec.saveFrame) }
        var wrongID = buffer
        wrongID[0] = 0x01
        #expect(throws: FrameError.invalidBufferReportID(0x01)) { try FrameCodec.stripReportID(wrongID) }
    }

    // 출처: 사전 확인 2-2·2-3 인덱스 기준. 인덱스 상수가 기록과 일치(LED R,G,B = [27]~[29], usage = [28], 섹션 [5], Key ID [6]).
    @Test func indexConstantsAreFrameIndexFromReportIDExcluded() {
        #expect(FrameIndex.header == 0)
        #expect(FrameIndex.checksumLow == 1)
        #expect(FrameIndex.checksumHigh == 2)
        #expect(FrameIndex.kind == 3)
        #expect(FrameIndex.section == 5)
        #expect(FrameIndex.keyID == 6)
        #expect(FrameIndex.ledRed == 27)
        #expect(FrameIndex.ledGreen == 28)
        #expect(FrameIndex.ledBlue == 29)
        #expect(FrameIndex.keyUsage == 28)
    }
}
