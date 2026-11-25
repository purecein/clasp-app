//
//  InputParserTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

// 인덱스 기준: reportID(0x21)를 제외한 63바이트 프레임의 [0]부터(FrameCodec과 같다). 키 리포트는 [0]=0x00.
// 데이터 출처: docs/clasp-preflight-report.md 3-1 키 리포트 기록. 기록된 바이트만 쓴다.
// 기록이 앞부분만 있는 리포트는 63바이트로 채우지 않고 기록된 길이 그대로 넣는다(InputParser는 [0],[4]~[8]만 본다).
// 기록에 없는 바이트를 채워 만든 프레임(24키 전수, 수정키 키 0·미디어 키 3의 `10`, 63바이트 0 채움)은 테스트하지 않는다.

private func bytes(_ hex: String) -> [UInt8] {
    hex.split(separator: " ").map { UInt8($0, radix: 16)! }
}

private enum Recorded {
    // 출처: 3-1 "추가 확인(macOS 프로토타입 hidprobe, 2026-11-15)": Key ID 20(K, usage 0x0e)을 누를 때 오는 3건
    static let press20 = bytes("00 4c 23 08 00 ff 00 10 14 14 0e")
    static let pressEnd20 = bytes("00 37 15 06 00 ff 00 11 14")
    static let usageRelease20 = bytes("00 3b 0f 06 00 ff 00 15 0e")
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

}

struct InputParserTests {
    // 출처: 3-1 Key ID 20 기록(`00 4c 23 08 00 ff 00 10 14 14 0e`): [7]=0x10, [8]=0x14=20
    @Test func pressReportYieldsKeyID() {
        var parser = InputParser()
        #expect(parser.process(Recorded.press20) == .keyDown(KeyEvent(keyID: 20)))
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
