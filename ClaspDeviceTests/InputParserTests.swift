//
//  InputParserTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

// 인덱스 기준: reportID(0x21)를 제외한 63바이트 프레임의 [0]부터(FrameCodec과 같다). 키 리포트는 [0]=0x00.
// 데이터 출처: docs/clasp-preflight-report.md 3-1 키 리포트 기록. 기록된 바이트만 쓴다.
// 기록이 앞부분만 있는 리포트는 63바이트로 채우지 않고 기록된 길이 그대로 넣는다(InputParser는 [0],[4]~[8]만 본다).
// 기록에 없는 바이트를 채워 만든 프레임은 테스트하지 않는다. 수정키 키 0·미디어 키 3의 `10`은 테스트 데이터 없음.
// 24키 `10`/`11`은 docs/reference/captures/p4-keys.md 실제 캡처(아래 Capture)를 쓴다.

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

enum Capture {
    // 출처: docs/reference/captures/p4-keys.md (2026-11-26 10:07:08~10:07:19 +0900 실제 장치 캡처, 63바이트, 키 설정 A~X). 표의 바이트를 그대로 복사함
    // 튜플: (종류 [7], Key ID [8], 프레임 63바이트 [0]부터)
    static let frames: [(kind: UInt8, keyID: Int, frame: [UInt8])] = [
        (0x10, 0, bytes("00 4c 05 08 00 ff 00 10 00 14 04 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 0, bytes("00 37 01 06 00 ff 00 11 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 1, bytes("00 4c 07 08 00 ff 00 10 01 14 05 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 1, bytes("00 37 02 06 00 ff 00 11 01 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 2, bytes("00 4c 09 08 00 ff 00 10 02 14 06 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 2, bytes("00 37 03 06 00 ff 00 11 02 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 3, bytes("00 4c 0b 08 00 ff 00 10 03 14 07 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 3, bytes("00 37 04 06 00 ff 00 11 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 7, bytes("00 4c 10 08 00 ff 00 10 07 14 08 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 7, bytes("00 37 08 06 00 ff 00 11 07 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 6, bytes("00 4c 10 08 00 ff 00 10 06 14 09 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 6, bytes("00 37 07 06 00 ff 00 11 06 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 5, bytes("00 4c 10 08 00 ff 00 10 05 14 0a 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 5, bytes("00 37 06 06 00 ff 00 11 05 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 4, bytes("00 4c 10 08 00 ff 00 10 04 14 0b 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 4, bytes("00 37 05 06 00 ff 00 11 04 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 8, bytes("00 4c 15 08 00 ff 00 10 08 14 0c 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 8, bytes("00 37 09 06 00 ff 00 11 08 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 9, bytes("00 4c 17 08 00 ff 00 10 09 14 0d 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 9, bytes("00 37 0a 06 00 ff 00 11 09 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 10, bytes("00 4c 19 08 00 ff 00 10 0a 14 0e 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 10, bytes("00 37 0b 06 00 ff 00 11 0a 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 11, bytes("00 4c 1b 08 00 ff 00 10 0b 14 0f 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 11, bytes("00 37 0c 06 00 ff 00 11 0b 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 15, bytes("00 4c 20 08 00 ff 00 10 0f 14 10 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 15, bytes("00 37 10 06 00 ff 00 11 0f 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 14, bytes("00 4c 20 08 00 ff 00 10 0e 14 11 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 14, bytes("00 37 0f 06 00 ff 00 11 0e 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 13, bytes("00 4c 20 08 00 ff 00 10 0d 14 12 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 13, bytes("00 37 0e 06 00 ff 00 11 0d 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 12, bytes("00 4c 20 08 00 ff 00 10 0c 14 13 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 12, bytes("00 37 0d 06 00 ff 00 11 0c 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 16, bytes("00 4c 25 08 00 ff 00 10 10 14 14 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 16, bytes("00 37 11 06 00 ff 00 11 10 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 17, bytes("00 4c 27 08 00 ff 00 10 11 14 15 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 17, bytes("00 37 12 06 00 ff 00 11 11 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 18, bytes("00 4c 29 08 00 ff 00 10 12 14 16 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 18, bytes("00 37 13 06 00 ff 00 11 12 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 19, bytes("00 4c 2b 08 00 ff 00 10 13 14 17 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 19, bytes("00 37 14 06 00 ff 00 11 13 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 23, bytes("00 4c 30 08 00 ff 00 10 17 14 18 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 23, bytes("00 37 18 06 00 ff 00 11 17 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 22, bytes("00 4c 30 08 00 ff 00 10 16 14 19 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 22, bytes("00 37 17 06 00 ff 00 11 16 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 21, bytes("00 4c 30 08 00 ff 00 10 15 14 1a 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 21, bytes("00 37 16 06 00 ff 00 11 15 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x10, 20, bytes("00 4c 30 08 00 ff 00 10 14 14 1b 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
        (0x11, 20, bytes("00 37 15 06 00 ff 00 11 14 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00")),
    ]
    static let presses = frames.filter { $0.kind == 0x10 }
    static let ends = frames.filter { $0.kind == 0x11 }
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

// 24키 실제 캡처 기반 테스트. 인덱스는 reportID 제외 63바이트의 [0] 기준, [7]=종류, [8]=Key ID.
struct InputParserCaptureTests {
    private static let captureOrder = [0, 1, 2, 3, 7, 6, 5, 4, 8, 9, 10, 11, 15, 14, 13, 12, 16, 17, 18, 19, 23, 22, 21, 20]

    @Test func captureHas24PressAnd24EndFramesOf63Bytes() {
        #expect(Capture.frames.count == 48)
        #expect(Capture.presses.count == 24)
        #expect(Capture.ends.count == 24)
        #expect(Capture.frames.allSatisfy { $0.frame.count == 63 })
    }

    @Test func allCaptureFramesHaveBytes4to6Equal00ff00() {
        for c in Capture.frames {
            #expect(Array(c.frame[4...6]) == [0x00, 0xff, 0x00], "Key ID \(c.keyID) kind \(c.kind)")
        }
    }

    @Test func all24PressFramesClassifyAsPressWithKeyIDAtIndex8() {
        for c in Capture.presses {
            #expect(c.frame[InputIndex.kind] == 0x10)
            #expect(InputParser.classify(c.frame) == .press(keyID: c.keyID), "Key ID \(c.keyID)")
            #expect(Int(c.frame[8]) == c.keyID)
        }
    }

    @Test func all24EndFramesClassifyAsPressEndWithKeyIDAtIndex8() {
        for c in Capture.ends {
            #expect(c.frame[InputIndex.kind] == 0x11)
            #expect(InputParser.classify(c.frame) == .pressEnd(keyID: c.keyID), "Key ID \(c.keyID)")
            #expect(Int(c.frame[8]) == c.keyID)
        }
    }

    @Test func captureOrderYields24KeyDownsInCaptureKeyIDOrderWithNoDuplicate() {
        var parser = InputParser()
        var downs: [Int] = []
        var duplicates = 0
        for c in Capture.frames {
            switch parser.process(c.frame) {
            case .keyDown(let e): downs.append(e.keyID)
            case .duplicatePress: duplicates += 1
            case .ignored: break
            }
        }
        #expect(downs.count == 24)
        #expect(downs == Self.captureOrder)
        #expect(duplicates == 0)
    }

    @Test func differentKeysPressesAreIndependent() {
        var parser = InputParser()
        let key0 = Capture.presses[0], key1 = Capture.presses[1]
        #expect(key0.keyID == 0 && key1.keyID == 1)
        #expect(parser.process(key0.frame) == .keyDown(KeyEvent(keyID: 0)))
        #expect(parser.process(key1.frame) == .keyDown(KeyEvent(keyID: 1)))
    }

    @Test func samePressTwiceWithoutEndIsDuplicateThenKeyDownAfterEnd() {
        var parser = InputParser()
        let press = Capture.presses[0], end = Capture.ends[0]
        #expect(press.keyID == 0 && end.keyID == 0)
        #expect(parser.process(press.frame) == .keyDown(KeyEvent(keyID: 0)))
        #expect(parser.process(press.frame) == .duplicatePress(keyID: 0))
        #expect(parser.process(end.frame) == .ignored(.pressEnd(keyID: 0)))
        #expect(parser.process(press.frame) == .keyDown(KeyEvent(keyID: 0)))
    }

    @Test func captureOrderIndexMapsToKeyLayoutRowAndColumn() {
        #expect(Capture.presses.map(\.keyID) == Self.captureOrder)
        for (i, c) in Capture.presses.enumerated() {
            #expect(KeyLayout.position(ofKeyID: c.keyID) == KeyPosition(row: i / 4 + 1, column: i % 4 + 1), "i=\(i) Key ID \(c.keyID)")
        }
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
