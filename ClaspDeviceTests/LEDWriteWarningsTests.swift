//
//  LEDWriteWarningsTests.swift
//  ClaspDeviceTests
//

import Testing
@testable import ClaspDevice

struct LEDWriteWarningsTests {
    @Test func unrelatedSuccessKeepsWarningUntilFailedKeyRecovers() {
        var warnings = LEDWriteWarnings()
        #expect(warnings.message == nil)
        warnings.recordEchoFailure(keyID: 3)
        warnings.recordSuccess(keyID: 4)
        #expect(warnings.message == "LED 쓰기 응답 없음(Key ID 3)")
        warnings.recordSuccess(keyID: 3)
        #expect(warnings.message == nil)
    }

    @Test func recoveryOfOneKeyKeepsOtherWarningsUntilAllRecover() {
        var warnings = LEDWriteWarnings()
        warnings.recordEchoFailure(keyID: 12)
        warnings.recordEchoFailure(keyID: 5)
        warnings.recordEchoFailure(keyID: 5)
        #expect(warnings.message == "LED 쓰기 응답 없음(Key ID 5)")
        warnings.recordSuccess(keyID: 5)
        #expect(warnings.message == "LED 쓰기 응답 없음(Key ID 12)")
        warnings.recordSuccess(keyID: 12)
        #expect(warnings.message == nil)
    }
}
