//
//  FrameCodec.swift
//  ClaspDevice
//

// 6x4F 설정 프레임 코덱(순수 Swift, IOKit·UI 무관). 근거: 설계 3장 F4~F8·F11, 6.6 / 사전 확인 2-2~2-6, 3-1.
//
// 인덱스 기준: 모든 인덱스는 reportID(0x21)를 제외한 63바이트 프레임의 [0]부터 센다.
// 즉 frame[0] == 0x12. 입력 콜백 버퍼(64바이트)는 [0]이 reportID 0x21이므로
// 프레임 인덱스 = 버퍼 인덱스 - 1 이다(`stripReportID`).

/// 프레임 인덱스 상수(reportID 제외 63바이트의 [0] 기준). 인덱스는 이 enum에만 둔다.
public enum FrameIndex {
    /// [0] 헤더 0x12
    public static let header = 0
    /// [1] 체크섬 하위 바이트, [2] 상위 바이트
    public static let checksumLow = 1
    public static let checksumHigh = 2
    /// [3] 길이 표시: 읽기 요청 0x04, 데이터 응답 0x3c
    public static let kind = 3
    /// [5] 섹션: 0x10 키 매핑, 0x11 LED
    public static let section = 5
    /// [6] Key ID
    public static let keyID = 6
    /// [23] LED 효과 필드: 하위 4비트 Light Mode, 상위 4비트(속도 2비트·Color Mode 등) 보존 (F17)
    public static let ledLightMode = 23
    /// [24] LED 효과 필드: Trigger Event (F17)
    public static let ledTriggerEvent = 24
    /// [25] LED 효과 필드: 켜짐 시간, 8ms 단위 (F17)
    public static let ledOnTime = 25
    /// [26] LED 효과 필드: 꺼짐 시간, 8ms 단위 (F17)
    public static let ledOffTime = 26
    /// [27][28][29] LED 프레임의 R, G, B (F7)
    public static let ledRed = 27
    public static let ledGreen = 28
    public static let ledBlue = 29
    /// [28] 키 매핑 프레임의 출력 usage (F7)
    public static let keyUsage = 28
    /// 체크섬 대상 시작([3]부터 [62]까지)
    public static let checksumBodyStart = 3
}

/// 프레임 상수.
public enum FrameConstant {
    /// reportID를 제외한 프레임 길이
    public static let length = 63
    /// 입력 콜백 버퍼 길이(reportID 포함)
    public static let bufferLength = 64
    public static let reportID: UInt8 = 0x21
    public static let header: UInt8 = 0x12
    /// 읽기 요청 [3]
    public static let requestKind: UInt8 = 0x04
    /// 데이터 응답 [3]
    public static let responseKind: UInt8 = 0x3c
    public static let sectionKeyMapping: UInt8 = 0x10
    public static let sectionLED: UInt8 = 0x11
    /// 체크섬 초기값(reportID 0x21 = 하위, 헤더 0x12 = 상위)
    public static let checksumSeed: UInt16 = 0x1221
    /// Save 프레임 앞 9바이트(F8, 사전 확인 2-4). 나머지 54바이트는 0
    public static let savePrefix: [UInt8] = [0x12, 0xca, 0x84, 0x06, 0x00, 0x0d, 0x00, 0x96, 0x72]
    /// Save 응답의 앞 6바이트(사전 확인 2-4·2-5). hidprobe2는 8바이트 `12 32 12 04 00 0d 00 00`을 기록
    public static let saveResponsePrefix: [UInt8] = [0x12, 0x32, 0x12, 0x04, 0x00, 0x0d]
    /// 제품명 읽기 요청 앞 6바이트(F11, 사전 확인 2-5). 나머지 0
    public static let productNameRequestPrefix: [UInt8] = [0x12, 0x26, 0x1e, 0x04, 0x0c, 0x01]
}

public enum FrameError: Error, Equatable, Sendable {
    case invalidLength(Int)
    case invalidHeader(UInt8)
    case invalidKind(UInt8)
    case checksumMismatch(expected: UInt16, actual: UInt16)
    case wrongSection(expected: UInt8, actual: UInt8)
    case invalidBufferReportID(UInt8)
}

/// 읽기 요청 섹션.
public enum FrameSection: UInt8, Sendable {
    case keyMapping = 0x10
    case led = 0x11
}

/// 검증을 마친 `3c` 데이터 응답. 63바이트 전체를 보존한다.
public struct ConfigResponse: Sendable, Equatable {
    public let section: UInt8
    public let keyID: UInt8
    public let bytes: [UInt8]
}

public enum FrameCodec {
    // MARK: 체크섬 (F5)

    /// 체크섬 값: 0x1221 + [3]..[62]을 LE 16비트 워드로 더한 합의 하위 16비트.
    /// hidprobe2 seal()과 같은 결과(홀수 인덱스는 하위, 짝수 인덱스는 상위 바이트 합 + 올림).
    public static func checksum(of frame: [UInt8]) -> UInt16 {
        var sum = UInt32(FrameConstant.checksumSeed)
        var i = FrameIndex.checksumBodyStart
        while i + 1 < FrameConstant.length {
            sum &+= UInt32(frame[i]) | (UInt32(frame[i + 1]) << 8)
            i += 2
        }
        // 63바이트이므로 [3]..[62]는 60개(짝수)라 짝이 맞는다
        return UInt16(truncatingIfNeeded: sum)
    }

    /// [1][2]에 체크섬을 채운 사본. 길이가 63이 아니면 오류.
    public static func sealed(_ frame: [UInt8]) throws(FrameError) -> [UInt8] {
        try requireLength(frame)
        var f = frame
        let c = checksum(of: f)
        f[FrameIndex.checksumLow] = UInt8(c & 0xff)
        f[FrameIndex.checksumHigh] = UInt8(c >> 8)
        return f
    }

    /// 수신 프레임의 [1][2]가 규칙과 맞는지.
    public static func isChecksumValid(_ frame: [UInt8]) -> Bool {
        guard frame.count == FrameConstant.length else { return false }
        let actual = UInt16(frame[FrameIndex.checksumLow]) | (UInt16(frame[FrameIndex.checksumHigh]) << 8)
        return actual == checksum(of: frame)
    }

    // MARK: 요청 (F4, F8, F11)

    /// 읽기 요청: `12 cs cs 04 00 <섹션> <KeyID>`, 나머지 0.
    public static func readRequest(section: FrameSection, keyID: UInt8) -> [UInt8] {
        var f = [UInt8](repeating: 0, count: FrameConstant.length)
        f[FrameIndex.header] = FrameConstant.header
        f[FrameIndex.kind] = FrameConstant.requestKind
        f[FrameIndex.section] = section.rawValue
        f[FrameIndex.keyID] = keyID
        return sealedUnchecked(f)
    }

    /// Save 프레임(F8): `12 ca 84 06 00 0d 00 96 72`, 나머지 0. 상수에서 만든다.
    public static let saveFrame: [UInt8] = {
        var f = [UInt8](repeating: 0, count: FrameConstant.length)
        f.replaceSubrange(0..<FrameConstant.savePrefix.count, with: FrameConstant.savePrefix)
        return f
    }()

    /// 제품명 읽기 요청(F11): `12 26 1e 04 0c 01`, 나머지 0.
    public static let productNameRequest: [UInt8] = {
        var f = [UInt8](repeating: 0, count: FrameConstant.length)
        f.replaceSubrange(0..<FrameConstant.productNameRequestPrefix.count, with: FrameConstant.productNameRequestPrefix)
        return f
    }()

    // MARK: 응답 파싱 (F4)

    /// `12 .. .. 3c` 응답을 검증한다. 길이 63, [0]=0x12, [3]=0x3c, 체크섬 일치가 아니면 오류.
    public static func parseConfigResponse(_ frame: [UInt8]) throws(FrameError) -> ConfigResponse {
        try requireLength(frame)
        guard frame[FrameIndex.header] == FrameConstant.header else {
            throw .invalidHeader(frame[FrameIndex.header])
        }
        guard frame[FrameIndex.kind] == FrameConstant.responseKind else {
            throw .invalidKind(frame[FrameIndex.kind])
        }
        try requireChecksum(frame)
        return ConfigResponse(section: frame[FrameIndex.section], keyID: frame[FrameIndex.keyID], bytes: frame)
    }

    // MARK: LED (F6, F7)

    /// LED 응답의 [27][28][29]만 R, G, B로 바꾸고 체크섬을 다시 계산한 프레임. 섹션이 0x11이 아니면 오류.
    public static func patchLED(_ response: ConfigResponse, red: UInt8, green: UInt8, blue: UInt8) throws(FrameError) -> [UInt8] {
        guard response.section == FrameConstant.sectionLED else {
            throw .wrongSection(expected: FrameConstant.sectionLED, actual: response.section)
        }
        var f = response.bytes
        f[FrameIndex.ledRed] = red
        f[FrameIndex.ledGreen] = green
        f[FrameIndex.ledBlue] = blue
        return try sealed(f)
    }

    /// LED 응답에서 효과 필드(F17)를 읽는다. [23] 하위 4비트 Light Mode(상위 4비트는 제외), [24] Trigger, [25] 켜짐, [26] 꺼짐 시간.
    /// 대상 외 바이트는 건드리지 않는다(F6). 섹션이 0x11이 아니면 오류.
    public static func ledEffect(of response: ConfigResponse) throws(FrameError) -> DeviceLEDEffect {
        guard response.section == FrameConstant.sectionLED else {
            throw .wrongSection(expected: FrameConstant.sectionLED, actual: response.section)
        }
        let b = response.bytes
        return DeviceLEDEffect(
            lightMode: b[FrameIndex.ledLightMode] & 0x0f,
            trigger: b[FrameIndex.ledTriggerEvent],
            onTime: b[FrameIndex.ledOnTime],
            offTime: b[FrameIndex.ledOffTime]
        )
    }

    /// LED 응답에 RGB와 효과 필드(F17)를 한 번에 패치하고 체크섬을 다시 계산한 프레임. 섹션이 0x11이 아니면 오류.
    ///
    /// - RGB [27][28][29] ← red/green/blue.
    /// - [23] 하위 4비트 ← effect.lightMode, [23] 상위 4비트(속도·Color Mode 등)는 읽은 값 그대로 둔다(F6, F17).
    /// - [24] ← effect.trigger.
    /// - [25][26]은 effect.onTime/offTime이 있을 때만 바꾸고, nil이면 읽은 값 그대로 둔다(보존).
    /// - 그 밖의 바이트(의미 모르는 필드 포함)는 읽은 값 그대로 둔다(F6). steady는 Light Mode0/Trigger0, 끔은 +000000.
    public static func patchLEDAndEffect(
        _ response: ConfigResponse,
        red: UInt8,
        green: UInt8,
        blue: UInt8,
        effect: DeviceLEDEffect
    ) throws(FrameError) -> [UInt8] {
        guard response.section == FrameConstant.sectionLED else {
            throw .wrongSection(expected: FrameConstant.sectionLED, actual: response.section)
        }
        var f = response.bytes
        f[FrameIndex.ledRed] = red
        f[FrameIndex.ledGreen] = green
        f[FrameIndex.ledBlue] = blue
        let lightModeByte = f[FrameIndex.ledLightMode]
        f[FrameIndex.ledLightMode] = (lightModeByte & 0xf0) | (effect.lightMode & 0x0f)
        f[FrameIndex.ledTriggerEvent] = effect.trigger
        if let onTime = effect.onTime { f[FrameIndex.ledOnTime] = onTime }
        if let offTime = effect.offTime { f[FrameIndex.ledOffTime] = offTime }
        return try sealed(f)
    }

    // MARK: 키 매핑 (F7, 읽기만)

    /// 키 매핑 응답의 [28] 출력 usage. 섹션이 0x10이 아니면 오류. 쓰기 기능은 없다.
    public static func keyUsage(of response: ConfigResponse) throws(FrameError) -> UInt8 {
        guard response.section == FrameConstant.sectionKeyMapping else {
            throw .wrongSection(expected: FrameConstant.sectionKeyMapping, actual: response.section)
        }
        return response.bytes[FrameIndex.keyUsage]
    }

    // MARK: 쓰기 확인 (6.6, 사전 확인 2-5)

    /// 에코 비교: 보낸 63바이트와 받은 63바이트가 같은가.
    public static func isEcho(sent: [UInt8], received: [UInt8]) -> Bool {
        sent.count == FrameConstant.length && sent == received
    }

    /// Save 응답 판별: 길이 63이고 앞 6바이트가 `12 32 12 04 00 0d`.
    /// 뒤쪽 57바이트의 내용은 기록이 없어 보지 않는다.
    public static func isSaveResponse(_ frame: [UInt8]) -> Bool {
        frame.count == FrameConstant.length
            && Array(frame.prefix(FrameConstant.saveResponsePrefix.count)) == FrameConstant.saveResponsePrefix
    }

    // MARK: 제품명 (F11)

    /// 응답 프레임 안에 `name`의 UTF-16LE 바이트열이 어느 위치에서든 들어 있는가.
    /// 응답 안의 배치(시작 인덱스, 길이 필드)는 사전 확인 문서에 기록이 없어 [미확인]이므로 위치를 가정하지 않는다.
    public static func containsProductName(_ frame: [UInt8], name: String) -> Bool {
        guard frame.count == FrameConstant.length else { return false }
        let needle = name.utf16.flatMap { [UInt8($0 & 0xff), UInt8($0 >> 8)] }
        guard !needle.isEmpty, needle.count <= frame.count else { return false }
        for start in 0...(frame.count - needle.count)
        where frame[start..<(start + needle.count)].elementsEqual(needle) {
            return true
        }
        return false
    }

    // MARK: 입력 버퍼

    /// 입력 콜백 버퍼(64바이트, [0]=0x21)에서 reportID를 떼어 63바이트 프레임을 돌려준다.
    /// 전송 계층(P3)이 쓸 순수 함수. 붙이는 쪽(0x21 + 프레임)은 P3에 둔다.
    public static func stripReportID(_ buffer: [UInt8]) throws(FrameError) -> [UInt8] {
        guard buffer.count == FrameConstant.bufferLength else { throw .invalidLength(buffer.count) }
        guard buffer[0] == FrameConstant.reportID else { throw .invalidBufferReportID(buffer[0]) }
        return Array(buffer.dropFirst())
    }

    // MARK: 내부

    private static func requireLength(_ frame: [UInt8]) throws(FrameError) {
        guard frame.count == FrameConstant.length else { throw .invalidLength(frame.count) }
    }

    private static func requireChecksum(_ frame: [UInt8]) throws(FrameError) {
        let expected = checksum(of: frame)
        let actual = UInt16(frame[FrameIndex.checksumLow]) | (UInt16(frame[FrameIndex.checksumHigh]) << 8)
        guard expected == actual else { throw .checksumMismatch(expected: expected, actual: actual) }
    }

    /// 길이가 이미 63임이 보장된 내부 프레임용.
    private static func sealedUnchecked(_ frame: [UInt8]) -> [UInt8] {
        var f = frame
        let c = checksum(of: f)
        f[FrameIndex.checksumLow] = UInt8(c & 0xff)
        f[FrameIndex.checksumHigh] = UInt8(c >> 8)
        return f
    }
}
