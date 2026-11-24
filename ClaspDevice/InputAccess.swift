//
//  InputAccess.swift
//  ClaspDevice
//

import ApplicationServices
import IOKit.hid

/// 입력 모니터링 관련 권한 상태 조회(요청하지 않음). P1에서 요청이 필요한지 확인하는 용도.
public enum InputAccess {
    public struct Snapshot: Sendable, Equatable {
        /// IOHIDCheckAccess(ListenEvent) 원시값: 0 granted, 1 denied, 2 unknown
        public var iohidListenEvent: UInt32
        /// CGPreflightListenEventAccess()
        public var cgPreflightListen: Bool
    }

    public static func snapshot() -> Snapshot {
        Snapshot(
            iohidListenEvent: IOHIDCheckAccess(kIOHIDRequestTypeListenEvent).rawValue,
            cgPreflightListen: CGPreflightListenEventAccess()
        )
    }
}
