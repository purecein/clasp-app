//
//  InputParserTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

// 인덱스 기준: reportID(0x21)를 제외한 63바이트 프레임의 [0]부터(FrameCodec과 같다). 키 리포트는 [0]=0x00.
// 데이터 출처: docs/clasp-preflight-report.md 3-1 키 리포트 기록. 기록된 바이트만 쓴다.
// 기록이 앞부분만 있는 리포트는 63바이트로 채우지 않고 기록된 길이 그대로 넣는다(InputParser는 [0],[4]~[8]만 본다).

private func bytes(_ hex: String) -> [UInt8] {
    hex.split(separator: " ").map { UInt8($0, radix: 16)! }
}

private enum Recorded {
    // 출처: 3-1 "추가 확인(macOS 프로토타입 hidprobe, 2026-11-15)": Key ID 20(K, usage 0x0e)을 누를 때 오는 3건
    static let press20 = bytes("00 4c 23 08 00 ff 00 10 14 14 0e")
    static let pressEnd20 = bytes("00 37 15 06 00 ff 00 11 14")
    static let usageRelease20 = bytes("00 3b 0f 06 00 ff 00 15 0e")
    // 출처: 3-1 `hidprobe2 keys` 기록: "키 21 → `…10 15 14 0f`, `…11 15`, `…15 0f`" ([1][2][3]은 `…`로 생략, 아래 prefix 참고)
    // 출처: 3-1 `hidprobe2 keys` 기록: 키 0(Shift+Win+4) 뗌 쪽 `00 50 2c 08 00 ff 00 13 0a 15 21`
    static let modifierRelease = bytes("00 50 2c 08 00 ff 00 13 0a 15 21")
    // 출처: 3-1 키 3(MediaControll, Brightness+): `00 a8 70 07 00 ff 00 81 6f 00`, `00 a8 01 07 00 ff 00 81 00`
    static let consumerPress = bytes("00 a8 70 07 00 ff 00 81 6f 00")
    static let consumerRelease = bytes("00 a8 01 07 00 ff 00 81 00")
    // 출처: 3-1 "그 밖에 `00 07 NN 0b …`(NN 증가)와 `00 28 01 06 …`이 반복해서 옴". 4바이트까지만 기록됨(NN은 기록 없어 07 NN의 값은 쓰지 않고 28 01 06만 사용)
    static let periodic28 = bytes("00 28 01 06")
    // 출처: 3-1 P3 앱 캡처: Key ID 20 LED 읽기 응답([0]=0x12) 앞 부분. 설정 응답은 키 리포트로 해석하지 않는다
    static let configResponsePrefix = bytes("12 d3 13 3c 00 11 14 01 00 00 00 26 1b fe 29 08 07 08 07 64")
    // 출처: 3-1 `hidprobe2 write`: Save 응답 `12 32 12 04 00 0d 00 00`
    static let saveResponse = bytes("12 32 12 04 00 0d 00 00")

    /// 출처: 3-1 `keys 90` 24키 전수. A~X(usage 0x04~0x1b)를 누른 순서의 Key ID
    static let keyIDsInPressOrder = [0, 1, 2, 3, 7, 6, 5, 4, 8, 9, 10, 11, 15, 14, 13, 12, 16, 17, 18, 19, 23, 22, 21, 20]

    /// 종류 `10`: `00 4c <(KeyID+usage+1)&FF> 08 00 ff 00 10 <KeyID> 14 <usage>`.
    /// 출처: 3-1 "종류 10은 [1]=0x4c, [2]=(Key ID+usage+1)&0xFF"(24키 전체에서 규칙이 맞음), [3]=0x08은 Key ID 20 기록에서 같은 위치.
    static func press(keyID: Int, usage: Int) -> [UInt8] {
        [0x00, 0x4c, UInt8((keyID + usage + 1) & 0xff), 0x08, 0x00, 0xff, 0x00, 0x10, UInt8(keyID), 0x14, UInt8(usage)]
    }
    /// 종류 `11`: `00 37 <KeyID+1> 06 00 ff 00 11 <KeyID>` (출처: 3-1 "종류 11은 [1]=0x37, [2]=(Key ID + 1)")
    static func pressEnd(keyID: Int) -> [UInt8] {
        [0x00, 0x37, UInt8(keyID + 1), 0x06, 0x00, 0xff, 0x00, 0x11, UInt8(keyID)]
    }
}

struct InputParserTests {
    // 출처: 3-1 Key ID 20 기록(`00 4c 23 08 00 ff 00 10 14 14 0e`): [7]=0x10, [8]=0x14=20
    @Test func pressReportYieldsKeyID() {
        var parser = InputParser()
        #expect(parser.process(Recorded.press20) == .keyDown(KeyEvent(keyID: 20)))
    }

    // 출처: 3-1 24키 전수. 24개 Key ID 모두 인덱스 8로 식별됨
    @Test func all24KeyIDsParse() {
        for (order, keyID) in Recorded.keyIDsInPressOrder.enumerated() {
            var parser = InputParser()
            let frame = Recorded.press(keyID: keyID, usage: 0x04 + order)
            #expect(parser.process(frame) == .keyDown(KeyEvent(keyID: keyID)))
        }
        #expect(Set(Recorded.keyIDsInPressOrder) == Set(0..<24))
    }

    // 출처: 위 규칙으로 만든 Key ID 20 프레임이 기록된 실제 프레임과 같다(생성 규칙 확인)
    @Test func generatedFrameMatchesRecorded() {
        #expect(Recorded.press(keyID: 20, usage: 0x0e) == Recorded.press20)
        #expect(Recorded.pressEnd(keyID: 20) == Recorded.pressEnd20)
    }

    // 출처: 3-1 63바이트 버퍼 길이는 [0]~[62]. 파서는 [8]까지만 보므로 길이에 의존하지 않는다(뒤를 0으로 채워도 같은 결과).
    // 채운 0은 기록된 값이 아니며 파서가 읽지 않는 위치다.
    @Test func lengthIndependent() {
        var parser = InputParser()
        let padded = Recorded.press20 + [UInt8](repeating: 0, count: 63 - Recorded.press20.count)
        #expect(padded.count == 63)
        #expect(parser.process(padded) == .keyDown(KeyEvent(keyID: 20)))
    }

    // 출처: 3-1 콜백 순서 "`10` → `11` → ... → `15`". 한 번의 누름은 10, 11, 15 순이며 이벤트는 하나
    @Test func fullPressSequenceGivesOneEvent() {
        var parser = InputParser()
        #expect(parser.process(Recorded.press20) == .keyDown(KeyEvent(keyID: 20)))
        #expect(parser.process(Recorded.pressEnd20) == .ignored(.pressEnd(keyID: 20)))
        #expect(parser.process(Recorded.usageRelease20) == .ignored(.otherKeyReport(kind: 0x15)))
    }

    // 출처: 설계 D3 방어 규칙. 데이터는 Key ID 20의 `10`(3-1)을 두 번 연속
    @Test func consecutivePressWithoutEndIsIgnored() {
        var parser = InputParser()
        #expect(parser.process(Recorded.press20) == .keyDown(KeyEvent(keyID: 20)))
        #expect(parser.process(Recorded.press20) == .duplicatePress(keyID: 20))
        #expect(parser.process(Recorded.press20) == .duplicatePress(keyID: 20))
    }

    // 출처: 3-1 Key ID 20 `10` → `11` → 다음 누름의 `10`. 11 뒤의 같은 키 10은 새 누름
    @Test func pressAfterEndIsNewPress() {
        var parser = InputParser()
        _ = parser.process(Recorded.press20)
        _ = parser.process(Recorded.pressEnd20)
        #expect(parser.process(Recorded.press20) == .keyDown(KeyEvent(keyID: 20)))
    }

    // 출처: 3-1 Key ID 20(`10 14 14 0e`)과 Key ID 21(`10 15 14 0f`) 기록. 다른 키의 10은 방어에 걸리지 않는다
    @Test func differentKeysAreIndependent() {
        var parser = InputParser()
        #expect(parser.process(Recorded.press(keyID: 20, usage: 0x0e)) == .keyDown(KeyEvent(keyID: 20)))
        #expect(parser.process(Recorded.press(keyID: 21, usage: 0x0f)) == .keyDown(KeyEvent(keyID: 21)))
        // 키 21의 11은 키 20의 방어 상태를 풀지 않는다
        _ = parser.process(Recorded.pressEnd(keyID: 21))
        #expect(parser.process(Recorded.press20) == .duplicatePress(keyID: 20))
    }

    // 출처: 15는 [8]이 usage(3-1 `…15 0e`)라 어느 키의 뗌인지 기록으로 확정 못 함 → 방어 상태를 풀지 않는다
    @Test func usageReleaseDoesNotClearState() {
        var parser = InputParser()
        _ = parser.process(Recorded.press20)
        _ = parser.process(Recorded.usageRelease20)
        #expect(parser.process(Recorded.press20) == .duplicatePress(keyID: 20))
    }

    // 해제·재연결 시 reset: 방어 상태 초기화
    @Test func resetClearsState() {
        var parser = InputParser()
        _ = parser.process(Recorded.press20)
        parser.reset()
        #expect(parser.process(Recorded.press20) == .keyDown(KeyEvent(keyID: 20)))
    }

    // 출처: 3-1 키 0(Shift+Win+4)의 뗌 리포트 종류 `13` (`… 13 0a 15 21`): [8]=0x0a는 Key ID가 아니다
    @Test func modifierReleaseKindIsNotAKeyEvent() {
        var parser = InputParser()
        #expect(parser.process(Recorded.modifierRelease) == .ignored(.otherKeyReport(kind: 0x13)))
    }

    // 출처: 3-1 키 3(미디어) 기록 `10 03 00`: Key ID가 [8]. 같은 프레임 형식이면 일반 키와 같이 이벤트.
    // [1][2][3]은 기록이 없어 규칙(종류 10)으로 채웠고 파서는 읽지 않는다. 이어서 오는 `81` 리포트는 키 이벤트가 아니다.
    @Test func consumerKeyPressUsesKeyID() {
        var parser = InputParser()
        let press3 = Recorded.press(keyID: 3, usage: 0).prefix(9) + [0x00]  // 00 .. 00 ff 00 10 03 00
        #expect(Array(press3[7...9]) == [0x10, 0x03, 0x00])
        #expect(parser.process(Array(press3)) == .keyDown(KeyEvent(keyID: 3)))
        #expect(parser.process(Recorded.consumerPress) == .ignored(.otherKeyReport(kind: 0x81)))
        #expect(parser.process(Recorded.consumerRelease) == .ignored(.otherKeyReport(kind: 0x81)))
        #expect(parser.process(Recorded.pressEnd(keyID: 3)) == .ignored(.pressEnd(keyID: 3)))
        #expect(parser.process(Array(press3)) == .keyDown(KeyEvent(keyID: 3)))
    }

    // 출처: 3-1 키 0 기록 `…10 00 12 0a 14 21`, `…11 00`: 수정키가 있어도 [7]=0x10, [8]=Key ID 0, 11도 옴
    @Test func modifierKeyPressUsesKeyID() {
        var parser = InputParser()
        let press0 = bytes("00 00 00 0a 00 ff 00 10 00 12 0a 14 21")  // [1][2]는 기록 없음(0으로 둠, 파서가 안 읽음), [3]=0x0a(기록)
        #expect(parser.process(press0) == .keyDown(KeyEvent(keyID: 0)))
        #expect(parser.process(Recorded.pressEnd(keyID: 0)) == .ignored(.pressEnd(keyID: 0)))
        #expect(parser.process(press0) == .keyDown(KeyEvent(keyID: 0)))
    }

    // Key ID 범위 밖(24 이상)은 무시. 기록에 없는 값이라 형식만 `10`인 경우의 방어를 시험한다(기록 데이터 변형: [8]만 0x18).
    @Test func outOfRangeKeyIDIgnored() {
        var parser = InputParser()
        var frame = Recorded.press20
        frame[InputIndex.keyID] = 24
        #expect(parser.process(frame) == .ignored(.invalidKeyID(kind: 0x10, value: 24)))
        frame[InputIndex.keyID] = 0xff
        #expect(parser.process(frame) == .ignored(.invalidKeyID(kind: 0x10, value: 0xff)))
    }

    // 출처: 3-1 반복 리포트 `00 28 01 06 …`: 4바이트만 기록되어 있어 키 리포트로 볼 수 없다(짧음)
    @Test func periodicReportIsNotKeyReport() {
        var parser = InputParser()
        #expect(parser.process(Recorded.periodic28) == .ignored(.notKeyReport))
        // 63바이트로 채운 형태에서도 [4]~[6] 표식이 없으면(채운 0) 키 리포트가 아니다. 채운 0은 기록값이 아님
        let padded = Recorded.periodic28 + [UInt8](repeating: 0, count: 59)
        #expect(parser.process(padded) == .ignored(.notKeyReport))
    }

    // 출처: 3-1 설정 응답 [0]=0x12 (LED 응답, Save 응답). 키 리포트와 섞이지 않는다
    @Test func configResponsesAreNotKeyReports() {
        var parser = InputParser()
        #expect(parser.process(Recorded.configResponsePrefix) == .ignored(.notKeyReport))
        #expect(parser.process(Recorded.saveResponse) == .ignored(.notKeyReport))
        #expect(parser.process([]) == .ignored(.notKeyReport))
    }
}

struct KeyLayoutTests {
    // 출처: 설계 2장 "Key ID 배열" 표(행 1~6, 열 1~4) 24칸 전부
    private static let table: [[Int]] = [
        [0, 1, 2, 3],
        [7, 6, 5, 4],
        [8, 9, 10, 11],
        [15, 14, 13, 12],
        [16, 17, 18, 19],
        [23, 22, 21, 20],
    ]

    @Test func allCellsMatchDesignTable() {
        for (r, row) in Self.table.enumerated() {
            for (c, keyID) in row.enumerated() {
                #expect(KeyLayout.position(ofKeyID: keyID) == KeyPosition(row: r + 1, column: c + 1), "Key ID \(keyID)")
            }
        }
    }

    @Test func outOfRangeIsNil() {
        #expect(KeyLayout.position(ofKeyID: -1) == nil)
        #expect(KeyLayout.position(ofKeyID: 24) == nil)
    }
}
