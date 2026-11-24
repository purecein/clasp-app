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

/// 인터페이스 A, B의 IORegistry entry ID. 없으면 nil.
public struct KeypadRegistryIDs: Sendable, Equatable {
    public var a: UInt64?
    public var b: UInt64?

    public init(a: UInt64? = nil, b: UInt64? = nil) {
        self.a = a
        self.b = b
    }

    public var isEmpty: Bool { a == nil && b == nil }
}

/// 이벤트 하나에 대한 차단 판정.
public struct SuppressionVerdict: Sendable, Equatable {
    public var drop: Bool
    public var matchesA: Bool
    public var matchesB: Bool
}

/// 판정 로직(순수 함수). 설계 D1:
/// - 장치 ID가 하나도 없으면 전부 통과
/// - sender ID가 nil(IOHID 이벤트 없음)이거나 0이면 통과(버리지 않는다)
/// - sender ID가 A 또는 B의 registry ID와 같으면 버린다
public enum SuppressionPolicy {
    public static func evaluate(senderID: UInt64?, ids: KeypadRegistryIDs) -> SuppressionVerdict {
        guard let senderID, senderID != 0, !ids.isEmpty else {
            return SuppressionVerdict(drop: false, matchesA: false, matchesB: false)
        }
        let matchesA = ids.a == senderID
        let matchesB = ids.b == senderID
        return SuppressionVerdict(drop: matchesA || matchesB, matchesA: matchesA, matchesB: matchesB)
    }
}

/// 열거된 키패드 장치와 registry ID를 담는 스레드 안전 저장소.
/// KeypadFinder(IOHIDManager 콜백)가 쓰고 EventSuppressor(탭 콜백)가 읽는다.
public final class KeypadIDStore: Sendable {
    private struct Entry {
        var interface: KeypadInterface
        var registryID: UInt64
    }

    private struct State {
        /// IOHIDDevice 포인터 값 -> 항목. 해제 콜백에서 장치를 찾는 데 쓴다.
        var devices: [UInt: Entry] = [:]
        var openResult: Int32?
    }

    private let state = Mutex(State())

    public init() {}

    public var ids: KeypadRegistryIDs {
        state.withLock { state in
            var result = KeypadRegistryIDs()
            for entry in state.devices.values {
                switch entry.interface {
                case .a: result.a = entry.registryID
                case .b: result.b = entry.registryID
                }
            }
            return result
        }
    }

    /// 마지막 IOHIDManagerOpen 결과(열지 않았으면 nil).
    public var openResult: Int32? {
        get { state.withLock { $0.openResult } }
        set { state.withLock { $0.openResult = newValue } }
    }

    func add(deviceKey: UInt, interface: KeypadInterface, registryID: UInt64) {
        state.withLock { $0.devices[deviceKey] = Entry(interface: interface, registryID: registryID) }
    }

    func remove(deviceKey: UInt) -> (KeypadInterface, UInt64)? {
        state.withLock { state in
            guard let entry = state.devices.removeValue(forKey: deviceKey) else { return nil }
            return (entry.interface, entry.registryID)
        }
    }

    func removeAll() {
        state.withLock { $0.devices.removeAll() }
    }
}
