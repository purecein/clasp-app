//
//  ClaspDeviceTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

struct ClaspDeviceTests {
    @Test func moduleLoads() {
        #expect(ClaspDeviceModule.name == "ClaspDevice")
    }
}
