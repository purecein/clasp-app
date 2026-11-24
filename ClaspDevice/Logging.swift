//
//  Logging.swift
//  ClaspDevice
//

import OSLog

/// 앱 전체가 쓰는 로거 정의(한 곳). 앱 타깃은 ClaspDevice를 import해서 쓴다.
/// category: device / input / action / led / ui (CLAUDE.md)
extension Logger {
    public static let subsystem = "Clasp"

    public static let device = Logger(subsystem: subsystem, category: "device")
    public static let input = Logger(subsystem: subsystem, category: "input")
    public static let action = Logger(subsystem: subsystem, category: "action")
    public static let led = Logger(subsystem: subsystem, category: "led")
    public static let ui = Logger(subsystem: subsystem, category: "ui")
}

/// 진단용 16진 표기(로그에서 registry ID, sender ID를 같은 형식으로 보이게 한다).
func hex(_ value: UInt64?) -> String {
    guard let value else { return "nil" }
    return "0x" + String(value, radix: 16)
}

func hexList(_ values: [UInt64]) -> String {
    values.isEmpty ? "-" : values.map { hex($0) }.joined(separator: ",")
}
