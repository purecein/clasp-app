//
//  SuppressionPolicy.swift
//  ClaspDevice
//

import Synchronization

/// 키패드의 두 HID 인터페이스(preflight 3-1).
/// A = UsagePage 0x01 / Usage 0x06(키보드), B = 0xFF00 / 0x01(벤더).
public enum KeypadInterface: Sendable, Equatable {
    case a
    case b
}

/// 인터페이스 하나의 registry ID. device는 IOHIDManager 장치의 서비스(AppleUserHIDDevice),
/// eventServices는 그 하위의 IOHIDEventService(키 이벤트의 sender ID가 가리키는 대상, 여러 개일 수 있음).
public struct InterfaceIDs: Sendable, Equatable {
    public var device: UInt64?
    public var eventServices: [UInt64]

    public init(device: UInt64? = nil, eventServices: [UInt64] = []) {
        self.device = device
        self.eventServices = eventServices
    }

    public var isEmpty: Bool { device == nil && eventServices.isEmpty }

    func match(_ senderID: UInt64) -> SenderMatch {
        if eventServices.contains(senderID) { return .eventService }
        if device == senderID { return .device }
        return .none
    }
}

/// sender ID가 무엇과 일치했는지.
public enum SenderMatch: Sendable, Equatable {
    case none
    case device
    case eventService
}

/// 인터페이스 A, B의 registry ID.
public struct KeypadRegistryIDs: Sendable, Equatable {
    public var a: InterfaceIDs
    public var b: InterfaceIDs

    public init(a: InterfaceIDs = InterfaceIDs(), b: InterfaceIDs = InterfaceIDs()) {
        self.a = a
        self.b = b
    }

    public var isEmpty: Bool { a.isEmpty && b.isEmpty }
}

/// 이벤트 하나에 대한 차단 판정.
public struct SuppressionVerdict: Sendable, Equatable {
    public var drop: Bool
    public var matchA: SenderMatch
    public var matchB: SenderMatch
}

/// 판정 로직(순수 함수). 설계 D1(관찰에 따라 대조 대상을 IOHIDEventService까지 넓힘):
/// - ID가 하나도 없으면 전부 통과
/// - sender ID가 nil(IOHID 이벤트 없음)이거나 0이면 통과(버리지 않는다)
/// - sender ID가 A 또는 B의 이벤트 서비스 ID, 또는 장치 ID와 같으면 버린다
public enum SuppressionPolicy {
    public static func evaluate(senderID: UInt64?, ids: KeypadRegistryIDs) -> SuppressionVerdict {
        guard let senderID, senderID != 0, !ids.isEmpty else {
            return SuppressionVerdict(drop: false, matchA: .none, matchB: .none)
        }
        let a = ids.a.match(senderID)
        let b = ids.b.match(senderID)
        return SuppressionVerdict(drop: a != .none || b != .none, matchA: a, matchB: b)
    }
}

/// 선택된 장치의 registry ID를 담는 스레드 안전 저장소.
/// DeviceCatalog(메인 스레드)가 쓰고 EventSuppressor(탭 콜백)가 읽는다.
public final class KeypadIDStore: Sendable {
    private let state = Mutex(KeypadRegistryIDs())

    public init() {}

    public var ids: KeypadRegistryIDs {
        state.withLock { $0 }
    }

    /// 값이 바뀌었으면 true.
    @discardableResult
    func set(_ ids: KeypadRegistryIDs) -> Bool {
        state.withLock { state in
            guard state != ids else { return false }
            state = ids
            return true
        }
    }
}
