//
//  Logging.swift
//  Clasp
//

import OSLog

extension Logger {
    nonisolated static let subsystem = "Clasp"

    nonisolated static let device = Logger(subsystem: subsystem, category: "device")
    nonisolated static let input = Logger(subsystem: subsystem, category: "input")
    nonisolated static let action = Logger(subsystem: subsystem, category: "action")
    nonisolated static let led = Logger(subsystem: subsystem, category: "led")
    nonisolated static let ui = Logger(subsystem: subsystem, category: "ui")
}
