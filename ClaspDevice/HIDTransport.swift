//
//  HIDTransport.swift
//  ClaspDevice
//

import Foundation
import IOKit
import IOKit.hid
import OSLog

// IOHIDManager 래퍼(설계 5.1 HIDTransport). DeviceCatalog와 드라이버가 함께 쓴다.
//
// - HIDTransport: 모든 HID 인터페이스의 연결·해제를 알린다(매니저는 열지 않는다. P1 확인: 열거에 Open이 필요 없다).
//   독점(seize) 옵션은 쓰지 않는다.
// - HIDChannel: 고른 인터페이스 하나를 IOHIDDeviceOpen(독점 아님)으로 열어 입력 리포트(reportID 0x21)를 받고,
//   SetReport(output, 0x21)로 보낸다. 요청-응답은 직렬 큐 하나로만 나가고, 응답은 조건(섹션·Key ID, 에코 등)으로 대응시킨다.
//
// 동시성: 매니저·장치를 메인 런루프(common modes)에 스케줄하므로 모든 콜백은 메인 스레드에서 불린다.
// 클래스는 @MainActor이고 C 콜백은 MainActor.assumeIsolated로 들어온다.

/// 0xe00002c5 = kIOReturnExclusiveAccess
let exclusiveAccessReturn = Int32(bitPattern: 0xe00002c5)

func hexString(_ bytes: [UInt8]) -> String {
    bytes.map { String(format: "%02x", $0) }.joined(separator: " ")
}

// MARK: - 인터페이스

/// 연결된 HID 인터페이스 하나(IOHIDDevice 래퍼).
@MainActor
public final class HIDInterface {
    let device: IOHIDDevice
    public internal(set) var info: HIDInterfaceInfo

    init(device: IOHIDDevice, info: HIDInterfaceInfo) {
        self.device = device
        self.info = info
    }
}

public enum HIDError: Error, Sendable, Equatable {
    /// IOHIDDeviceOpen 실패(0xe00002c5면 독점 접근: Karabiner Modify events 가능성, 설계 7장)
    case openFailed(Int32)
    case notOpen
    case setReportFailed(Int32)
    /// 응답 대기 시간 초과
    case timeout
    /// 대기 중 채널이 닫힘(장치 해제 등)
    case closed
}

/// 입력 프레임이 기다리는 응답인지 판단하는 조건.
public struct FrameMatch: Sendable {
    public let description: String
    public let test: @Sendable ([UInt8]) -> Bool

    public init(_ description: String, test: @escaping @Sendable ([UInt8]) -> Bool) {
        self.description = description
        self.test = test
    }
}

// MARK: - 전송 계층

@MainActor
public final class HIDTransport {
    /// 새 인터페이스가 연결될 때(속성·이벤트 서비스 ID 계산을 마친 뒤)
    public var onAttach: ((HIDInterface) -> Void)?
    /// 인터페이스가 해제될 때
    public var onDetach: ((HIDInterface) -> Void)?
    /// IOHIDEventService가 새로 나타날 때(핫플러그 때 이벤트 서비스가 장치 매칭보다 늦게 붙는 경우)
    public var onEventServiceAppeared: (() -> Void)?

    private var manager: IOHIDManager?
    private var interfaces: [UInt: HIDInterface] = [:]
    private var nextSequence = 0
    private var retainedContext: Unmanaged<HIDTransport>?
    private var notificationPort: IONotificationPortRef?
    private var eventServiceIterator: io_iterator_t = 0

    public init() {}

    public var connectedInterfaces: [HIDInterface] { interfaces.values.sorted { $0.info.sequence < $1.info.sequence } }

    public func start() {
        guard manager == nil else { return }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(manager, nil)  // 모든 HID 장치(후보 목록용). 열지도 보내지도 않는다.

        let context = Unmanaged.passRetained(self)
        retainedContext = context
        IOHIDManagerRegisterDeviceMatchingCallback(manager, transportMatchingCallback, context.toOpaque())
        IOHIDManagerRegisterDeviceRemovalCallback(manager, transportRemovalCallback, context.toOpaque())
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        self.manager = manager

        if let port = IONotificationPortCreate(kIOMainPortDefault) {
            notificationPort = port
            CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .commonModes)
            let kr = IOServiceAddMatchingNotification(
                port, kIOFirstMatchNotification, IOServiceMatching("IOHIDEventService"),
                transportEventServiceCallback, context.toOpaque(), &eventServiceIterator)
            if kr == KERN_SUCCESS {
                drain(eventServiceIterator)  // 알림을 무장시킨다
            } else {
                Logger.device.error("IOHIDEventService 알림 등록 실패 \(kr, privacy: .public)")
            }
        }
        Logger.device.info("HIDTransport 시작(매니저는 열지 않음)")
    }

    public func stop() {
        guard let manager else { return }
        IOHIDManagerRegisterDeviceMatchingCallback(manager, nil, nil)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, nil, nil)
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        if eventServiceIterator != 0 {
            IOObjectRelease(eventServiceIterator)
            eventServiceIterator = 0
        }
        if let port = notificationPort {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .commonModes)
            IONotificationPortDestroy(port)
            notificationPort = nil
        }
        self.manager = nil
        retainedContext?.release()
        retainedContext = nil
        interfaces.removeAll()
        Logger.device.info("HIDTransport 중지")
    }

    /// 인터페이스를 독점 없이 열어 채널을 만든다.
    public func openChannel(for interface: HIDInterface) -> Result<HIDChannel, HIDError> {
        let result = IOHIDDeviceOpen(interface.device, IOOptionBits(kIOHIDOptionsTypeNone))
        guard result == kIOReturnSuccess else {
            if result == exclusiveAccessReturn {
                Logger.device.error("IOHIDDeviceOpen 실패 0xe00002c5(독점 접근). Karabiner-Elements에서 이 키패드의 Modify events가 켜져 있을 수 있습니다. 끄고 다시 시도하세요")
            } else {
                Logger.device.error("IOHIDDeviceOpen 실패 0x\(String(UInt32(bitPattern: result), radix: 16), privacy: .public)")
            }
            return .failure(.openFailed(result))
        }
        Logger.device.info("IOHIDDeviceOpen 성공 deviceID=\(hex(interface.info.registryID), privacy: .public)")
        return .success(HIDChannel(device: interface.device))
    }

    /// 지정한 인터페이스들의 이벤트 서비스 ID를 다시 계산한다. 바뀐 인터페이스의 handle 목록을 돌려준다.
    @discardableResult
    public func rescanEventServices(of handles: [UInt]) -> [UInt] {
        var changed: [UInt] = []
        for handle in handles {
            guard let interface = interfaces[handle] else { continue }
            let service = IOHIDDeviceGetService(interface.device)
            guard service != 0 else { continue }
            let found = eventServiceIDs(below: service)
            if found != interface.info.eventServiceIDs {
                interface.info.eventServiceIDs = found
                changed.append(handle)
            }
        }
        return changed
    }

    // MARK: 콜백에서 호출

    fileprivate func deviceAttached(_ device: IOHIDDevice) {
        let handle = handleKey(device)
        guard interfaces[handle] == nil else { return }
        let service = IOHIDDeviceGetService(device)
        var registryID: UInt64 = 0
        guard service != 0, IORegistryEntryGetRegistryEntryID(service, &registryID) == KERN_SUCCESS else {
            Logger.device.error("registry entry ID를 얻지 못함(HID 인터페이스 무시)")
            return
        }
        let usb = usbHostDevice(above: service)
        defer { if let usb { IOObjectRelease(usb.service) } }

        let info = HIDInterfaceInfo(
            handle: handle, registryID: registryID,
            usbDeviceRegistryID: usb?.registryID,
            locationID: intProperty(device, kIOHIDLocationIDKey),
            vendorID: intProperty(device, kIOHIDVendorIDKey) ?? -1,
            productID: intProperty(device, kIOHIDProductIDKey) ?? -1,
            manufacturer: stringProperty(device, kIOHIDManufacturerKey),
            product: stringProperty(device, kIOHIDProductKey),
            serial: stringProperty(device, kIOHIDSerialNumberKey),
            usagePage: intProperty(device, kIOHIDPrimaryUsagePageKey) ?? -1,
            usage: intProperty(device, kIOHIDPrimaryUsageKey) ?? -1,
            eventServiceIDs: eventServiceIDs(below: service),
            sequence: nextSequence)
        nextSequence += 1
        let interface = HIDInterface(device: device, info: info)
        interfaces[handle] = interface
        Logger.device.debug("HID 인터페이스 연결 deviceID=\(hex(registryID), privacy: .public) VID=\(info.vendorID, privacy: .public) PID=\(info.productID, privacy: .public) page=0x\(String(info.usagePage, radix: 16), privacy: .public) usage=\(info.usage, privacy: .public) usbDevice=\(hex(info.usbDeviceRegistryID), privacy: .public)")
        onAttach?(interface)
    }

    fileprivate func deviceRemoved(_ device: IOHIDDevice) {
        guard let interface = interfaces.removeValue(forKey: handleKey(device)) else { return }
        Logger.device.debug("HID 인터페이스 해제 deviceID=\(hex(interface.info.registryID), privacy: .public)")
        onDetach?(interface)
    }

    fileprivate func eventServiceAppeared() {
        onEventServiceAppeared?()
    }
}

// MARK: - 채널

/// 열린 인터페이스 하나의 입출력. 요청은 `serial` 블록 안에서 하나씩만 나간다.
@MainActor
public final class HIDChannel {
    /// 요청을 기다리는 중이 아닐 때 도착했거나 대응되지 않은 입력 프레임(63바이트, reportID 제외). 키 이벤트·주기 리포트가 여기로 온다.
    public var onUnsolicited: (([UInt8]) -> Void)?
    #if DEBUG
    /// true면 보내고 받은 프레임 전체를 device 로그(info)에 남긴다(개발용).
    public var traceFrames = false
    #endif
    /// 응답 대기 시간. 캡처상 응답은 17~58ms(사전 확인 2-5). 값의 근거는 progress.md.
    public var defaultTimeout: Duration = .milliseconds(300)

    public private(set) var requestCount = 0
    public private(set) var timeoutCount = 0
    public private(set) var minLatency: Duration?
    public private(set) var maxLatency: Duration?

    private let device: IOHIDDevice
    private let buffer: UnsafeMutablePointer<UInt8>
    private var retainedContext: Unmanaged<HIDChannel>?
    private var isOpen = true

    private struct Pending {
        var id: UInt64
        var match: FrameMatch
        var continuation: CheckedContinuation<[UInt8], any Error>
    }
    private var pending: Pending?
    private var nextRequestID: UInt64 = 0

    // 직렬 큐: 한 번에 하나의 serial 블록만 실행한다(FIFO).
    private var busy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(device: IOHIDDevice) {
        self.device = device
        buffer = .allocate(capacity: FrameConstant.bufferLength)
        buffer.initialize(repeating: 0, count: FrameConstant.bufferLength)

        let context = Unmanaged.passRetained(self)
        retainedContext = context
        IOHIDDeviceRegisterInputReportCallback(device, buffer, FrameConstant.bufferLength, channelInputCallback, context.toOpaque())
        IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
    }

    public var isConnected: Bool { isOpen }

    /// 닫는다. 대기 중인 요청은 .closed로 실패한다. 여러 번 불러도 된다.
    public func close() {
        guard isOpen else { return }
        isOpen = false
        IOHIDDeviceRegisterInputReportCallback(device, buffer, FrameConstant.bufferLength, nil, nil)
        IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        retainedContext?.release()
        retainedContext = nil
        buffer.deallocate()
        if let pending {
            self.pending = nil
            pending.continuation.resume(throwing: HIDError.closed)
        }
        Logger.device.info("HIDChannel 닫음 요청=\(self.requestCount, privacy: .public) 시간초과=\(self.timeoutCount, privacy: .public)")
    }

    /// 쓰기·요청 묶음을 직렬 큐에 올려 하나씩 실행한다. 읽기-수정-쓰기 전체를 한 블록에 넣어 사이에 다른 쓰기가 끼지 않게 한다.
    public func serial<T>(_ body: (Exchange) async throws -> T) async throws -> T {
        if busy {
            await withCheckedContinuation { waiters.append($0) }
        } else {
            busy = true
        }
        defer {
            if waiters.isEmpty {
                busy = false
            } else {
                waiters.removeFirst().resume()  // busy는 true로 유지(다음 블록에 넘김)
            }
        }
        return try await body(Exchange(channel: self))
    }

    /// serial 블록 안에서만 쓰는 요청 핸들.
    @MainActor
    public struct Exchange {
        fileprivate let channel: HIDChannel

        /// 63바이트 프레임을 보내고(reportID 0x21 + 프레임), 조건에 맞는 입력 프레임을 기다린다.
        /// 조건에 맞지 않는 프레임은 대응시키지 않고 onUnsolicited로 넘긴다(응답이 다음 요청 뒤에 올 수 있음).
        public func request(_ frame: [UInt8], expecting match: FrameMatch, timeout: Duration? = nil) async throws -> [UInt8] {
            try await channel.send(frame, expecting: match, timeout: timeout ?? channel.defaultTimeout)
        }
    }

    // MARK: 내부

    private func send(_ frame: [UInt8], expecting match: FrameMatch, timeout: Duration) async throws -> [UInt8] {
        guard isOpen else { throw HIDError.notOpen }
        precondition(frame.count == FrameConstant.length, "프레임은 63바이트")
        nextRequestID += 1
        let id = nextRequestID
        let started = ContinuousClock.now
        #if DEBUG
        if traceFrames {
            Logger.device.info("송신 \(hexString(frame), privacy: .public)")
        }
        #endif

        let timeoutTask = Task { [weak self] in
            try await Task.sleep(for: timeout)
            self?.timedOut(id)
        }
        defer { timeoutTask.cancel() }

        let response: [UInt8]
        do {
            response = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[UInt8], any Error>) in
                pending = Pending(id: id, match: match, continuation: continuation)
                // 응답은 런루프로 오므로 pending을 먼저 두고 보내도 놓치지 않는다.
                let output = [FrameConstant.reportID] + frame
                let result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, CFIndex(FrameConstant.reportID), output, output.count)
                if result != kIOReturnSuccess {
                    pending = nil
                    continuation.resume(throwing: HIDError.setReportFailed(result))
                } else if frame[FrameIndex.section] == FrameSection.led.rawValue,
                          frame[FrameIndex.kind] == FrameConstant.responseKind {
                    let key = frame[FrameIndex.keyID]
                    let fields = Array(frame[FrameIndex.ledLightMode...FrameIndex.ledBlue])
                    Logger.led.info("LED 쓰기 keyID=\(key, privacy: .public) [23]~[29]=\(hexString(fields), privacy: .public)")
                }
            }
        } catch let error as HIDError {
            if error == .timeout {
                timeoutCount += 1
                Logger.device.warning("응답 시간 초과 기다린 조건=\(match.description, privacy: .public)")
            }
            requestCount += 1
            throw error
        }
        let elapsed = ContinuousClock.now - started
        requestCount += 1
        minLatency = minLatency.map { min($0, elapsed) } ?? elapsed
        maxLatency = maxLatency.map { max($0, elapsed) } ?? elapsed
        #if DEBUG
        if traceFrames {
            Logger.device.info("수신(\(elapsed.milliseconds, privacy: .public)ms) \(hexString(response), privacy: .public)")
        }
        #endif
        return response
    }

    private func timedOut(_ id: UInt64) {
        guard let current = pending, current.id == id else { return }
        pending = nil
        current.continuation.resume(throwing: HIDError.timeout)
    }

    fileprivate func received(reportID: UInt32, bytes: [UInt8]) {
        guard isOpen, reportID == UInt32(FrameConstant.reportID) else { return }
        let frame: [UInt8]
        do {
            frame = try FrameCodec.stripReportID(bytes)
        } catch {
            Logger.device.warning("입력 리포트 형식 오류: \(String(describing: error), privacy: .public) \(hexString(bytes), privacy: .public)")
            return
        }
        if let current = pending, current.match.test(frame) {
            pending = nil
            current.continuation.resume(returning: frame)
        } else {
            onUnsolicited?(frame)
        }
    }
}

extension Duration {
    /// 로그용 밀리초(소수 첫째 자리까지는 버림)
    var milliseconds: Int {
        let (seconds, attoseconds) = components
        return Int(seconds) * 1000 + Int(attoseconds / 1_000_000_000_000_000)
    }
}

// MARK: - 이벤트 서비스·레지스트리 탐색

/// iterator를 끝까지 비운다(각 항목 release).
private func drain(_ iterator: io_iterator_t) {
    while case let entry = IOIteratorNext(iterator), entry != 0 {
        IOObjectRelease(entry)
    }
}

/// 장치 서비스 하위의 IOHIDEventService registry ID들(정렬).
func eventServiceIDs(below service: io_service_t) -> [UInt64] {
    var iterator: io_iterator_t = 0
    guard IORegistryEntryCreateIterator(service, kIOServicePlane, IOOptionBits(kIORegistryIterateRecursively), &iterator) == KERN_SUCCESS else {
        return []
    }
    defer { IOObjectRelease(iterator) }
    var result: [UInt64] = []
    while case let entry = IOIteratorNext(iterator), entry != 0 {
        defer { IOObjectRelease(entry) }
        var id: UInt64 = 0
        if IOObjectConformsTo(entry, "IOHIDEventService") != 0,
           IORegistryEntryGetRegistryEntryID(entry, &id) == KERN_SUCCESS {
            result.append(id)
        }
    }
    return result.sorted()
}

/// 서비스의 조상 중 가장 가까운 IOUSBHostDevice(+1 retain된 service와 registry ID). 호출자가 release한다.
private func usbHostDevice(above service: io_service_t) -> (service: io_service_t, registryID: UInt64)? {
    var current = service
    IOObjectRetain(current)
    for _ in 0..<8 {
        var parent: io_registry_entry_t = 0
        guard IORegistryEntryGetParentEntry(current, kIOServicePlane, &parent) == KERN_SUCCESS else {
            IOObjectRelease(current)
            return nil
        }
        IOObjectRelease(current)
        current = parent
        if IOObjectConformsTo(current, "IOUSBHostDevice") != 0 {
            var id: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(current, &id) == KERN_SUCCESS else {
                IOObjectRelease(current)
                return nil
            }
            return (current, id)
        }
    }
    IOObjectRelease(current)
    return nil
}

private func handleKey(_ device: IOHIDDevice) -> UInt {
    UInt(bitPattern: Unmanaged.passUnretained(device).toOpaque())
}

private func intProperty(_ device: IOHIDDevice, _ key: String) -> Int? {
    IOHIDDeviceGetProperty(device, key as CFString) as? Int
}

private func stringProperty(_ device: IOHIDDevice, _ key: String) -> String? {
    IOHIDDeviceGetProperty(device, key as CFString) as? String
}

// MARK: - C 콜백 (캡처 없는 함수 포인터, 메인 런루프에서 불림)

private let transportMatchingCallback: IOHIDDeviceCallback = { context, _, _, device in
    guard let context else { return }
    let transport = Unmanaged<HIDTransport>.fromOpaque(context).takeUnretainedValue()
    nonisolated(unsafe) let device = device
    MainActor.assumeIsolated { transport.deviceAttached(device) }
}

private let transportRemovalCallback: IOHIDDeviceCallback = { context, _, _, device in
    guard let context else { return }
    let transport = Unmanaged<HIDTransport>.fromOpaque(context).takeUnretainedValue()
    nonisolated(unsafe) let device = device
    MainActor.assumeIsolated { transport.deviceRemoved(device) }
}

private let transportEventServiceCallback: IOServiceMatchingCallback = { context, iterator in
    guard let context else { return }
    drain(iterator)  // 알림을 다시 무장시킨다
    let transport = Unmanaged<HIDTransport>.fromOpaque(context).takeUnretainedValue()
    MainActor.assumeIsolated { transport.eventServiceAppeared() }
}

private let channelInputCallback: IOHIDReportCallback = { context, _, _, _, reportID, report, length in
    guard let context else { return }
    let bytes = Array(UnsafeBufferPointer(start: report, count: Int(length)))
    let channel = Unmanaged<HIDChannel>.fromOpaque(context).takeUnretainedValue()
    MainActor.assumeIsolated { channel.received(reportID: reportID, bytes: bytes) }
}
