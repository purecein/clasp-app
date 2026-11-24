//
//  KeypadFinder.swift
//  ClaspDevice
//

import Foundation
import IOKit
import IOKit.hid
import OSLog

/// 임시 장치 찾기(P1). P3에서 DeviceCatalog로 바뀐다.
///
/// IOHIDManager로 VID 0x8089 / PID 0x0008 장치를 매칭해 인터페이스 A(0x01/0x06)와
/// B(0xFF00/0x01)의 registry entry ID를 얻고, 연결·해제 콜백으로 갱신한다(D1).
/// 독점(seize) 옵션은 쓰지 않는다.
///
/// 동시성: 매니저를 메인 런루프(common modes)에 스케줄하므로 콜백은 메인 스레드에서 불리지만,
/// 콜백은 스레드 안전한 KeypadIDStore만 만지므로 어느 스레드에서 불려도 안전하다.
/// 생명주기(start/stop)는 메인 액터.
@MainActor
public final class KeypadFinder {
    public static let vendorID = 0x8089
    public static let productID = 0x0008

    public let store = KeypadIDStore()

    private let openManager: Bool
    private var manager: IOHIDManager?
    private var isOpen = false
    /// 콜백 context로 넘긴 store의 +1 참조(stop에서 해제).
    private var retainedContext: Unmanaged<KeypadIDStore>?

    /// - Parameter openManager: false면 IOHIDManagerOpen을 호출하지 않고 열거·콜백만 쓴다.
    public init(openManager: Bool = true) {
        self.openManager = openManager
    }

    public func start() {
        guard manager == nil else { return }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching: [String: Int] = [
            kIOHIDVendorIDKey: Self.vendorID,
            kIOHIDProductIDKey: Self.productID,
        ]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)

        let context = Unmanaged.passRetained(store)
        retainedContext = context
        IOHIDManagerRegisterDeviceMatchingCallback(manager, matchingCallback, context.toOpaque())
        IOHIDManagerRegisterDeviceRemovalCallback(manager, removalCallback, context.toOpaque())
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        self.manager = manager

        if openManager {
            let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            store.openResult = result
            isOpen = result == kIOReturnSuccess
            if result == kIOReturnSuccess {
                Logger.device.info("IOHIDManagerOpen 성공")
            } else if result == Int32(bitPattern: 0xe00002c5) {
                Logger.device.error("IOHIDManagerOpen 실패 0xe00002c5(독점 접근). Karabiner-Elements에서 이 키패드의 Modify events가 켜져 있을 수 있습니다. 끄고 다시 시도하세요")
            } else {
                Logger.device.error("IOHIDManagerOpen 실패 0x\(String(UInt32(bitPattern: result), radix: 16), privacy: .public)")
            }
        } else {
            Logger.device.info("IOHIDManagerOpen을 호출하지 않음(열거·콜백만 사용)")
        }
    }

    public func stop() {
        guard let manager else { return }
        IOHIDManagerRegisterDeviceMatchingCallback(manager, nil, nil)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, nil, nil)
        if isOpen {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            isOpen = false
        }
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        self.manager = nil
        retainedContext?.release()
        retainedContext = nil
        store.removeAll()
        store.openResult = nil
        Logger.device.info("KeypadFinder 중지")
    }
}

// MARK: - IOHIDManager 콜백 (캡처 없는 C 함수 포인터)

private func deviceKey(_ device: IOHIDDevice) -> UInt {
    UInt(bitPattern: Unmanaged.passUnretained(device).toOpaque())
}

private func intProperty(_ device: IOHIDDevice, _ key: String) -> Int? {
    IOHIDDeviceGetProperty(device, key as CFString) as? Int
}

private let matchingCallback: IOHIDDeviceCallback = { context, _, _, device in
    guard let context else { return }
    let store = Unmanaged<KeypadIDStore>.fromOpaque(context).takeUnretainedValue()

    let page = intProperty(device, kIOHIDPrimaryUsagePageKey)
    let usage = intProperty(device, kIOHIDPrimaryUsageKey)
    let interface: KeypadInterface
    switch (page, usage) {
    case (0x01, 0x06): interface = .a
    case (0xFF00, 0x01): interface = .b
    default:
        Logger.device.info("키패드의 다른 인터페이스 무시 page=\(page ?? -1, privacy: .public) usage=\(usage ?? -1, privacy: .public)")
        return
    }

    var registryID: UInt64 = 0
    let service = IOHIDDeviceGetService(device)
    guard service != 0,
          IORegistryEntryGetRegistryEntryID(service, &registryID) == KERN_SUCCESS else {
        Logger.device.error("registry entry ID를 얻지 못함 interface=\(interface == .a ? "A" : "B", privacy: .public)")
        return
    }
    store.add(deviceKey: deviceKey(device), interface: interface, registryID: registryID)
    Logger.device.info("키패드 연결 interface=\(interface == .a ? "A" : "B", privacy: .public) registryID=\(hex(registryID), privacy: .public)")
}

private let removalCallback: IOHIDDeviceCallback = { context, _, _, device in
    guard let context else { return }
    let store = Unmanaged<KeypadIDStore>.fromOpaque(context).takeUnretainedValue()
    if let (interface, id) = store.remove(deviceKey: deviceKey(device)) {
        Logger.device.info("키패드 해제 interface=\(interface == .a ? "A" : "B", privacy: .public) registryID=\(hex(id), privacy: .public)")
    }
}
