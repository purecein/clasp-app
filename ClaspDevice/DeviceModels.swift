//
//  DeviceModels.swift
//  ClaspDevice
//

// DeviceCatalog가 쓰는 순수 값 타입과 판단 로직(IOKit 무관, 단위 테스트 대상). 근거: 설계 D11, 5.1, 7장.

/// HID 인터페이스 하나의 정보(연결 시점의 속성 + 이벤트 서비스 registry ID).
public struct HIDInterfaceInfo: Sendable, Equatable {
    /// 연결 중인 IOHIDDevice를 구분하는 값(포인터 값). 해제 콜백에서 찾는 데 쓴다.
    public var handle: UInt
    /// IOHIDDeviceGetService의 registry ID(AppleUserHIDDevice)
    public var registryID: UInt64
    /// 조상 IOUSBHostDevice의 registry ID(없으면 nil). 물리 장치 묶음의 1순위 기준.
    public var usbDeviceRegistryID: UInt64?
    /// HID 속성 LocationID. 묶음의 2순위 기준(VID, PID와 함께).
    public var locationID: Int?
    public var vendorID: Int
    public var productID: Int
    public var manufacturer: String?
    public var product: String?
    /// IOHIDDevice가 보고한 시리얼(SerialNumber 속성). 보고하지 않으면 nil.
    public var serial: String?
    public var usagePage: Int
    public var usage: Int
    /// 이 인터페이스 하위의 IOHIDEventService registry ID들
    public var eventServiceIDs: [UInt64]
    /// 인식된 순서(작을수록 먼저). "먼저 인식된 1대" 판단에 쓴다.
    public var sequence: Int

    public init(
        handle: UInt, registryID: UInt64, usbDeviceRegistryID: UInt64? = nil, locationID: Int? = nil,
        vendorID: Int, productID: Int, manufacturer: String? = nil, product: String? = nil, serial: String? = nil,
        usagePage: Int, usage: Int, eventServiceIDs: [UInt64] = [], sequence: Int
    ) {
        self.handle = handle
        self.registryID = registryID
        self.usbDeviceRegistryID = usbDeviceRegistryID
        self.locationID = locationID
        self.vendorID = vendorID
        self.productID = productID
        self.manufacturer = manufacturer
        self.product = product
        self.serial = serial
        self.usagePage = usagePage
        self.usage = usage
        self.eventServiceIDs = eventServiceIDs
        self.sequence = sequence
    }

    /// 키보드 인터페이스(usage page 0x01 / usage 6)
    public var isKeyboard: Bool { usagePage == 0x01 && usage == 0x06 }
    /// 벤더 정의 인터페이스(usage page 0xFF00 이상)
    public var isVendorDefined: Bool { usagePage >= 0xFF00 }
}

/// 같은 장치 판단에 쓰는 식별 정보(설정 파일 6.1의 `match`).
public struct DeviceIdentity: Sendable, Equatable {
    public var vendorID: Int
    public var productID: Int
    public var manufacturer: String?
    public var product: String?
    /// 장치가 보고하지 않으면 nil
    public var serial: String?

    public init(vendorID: Int, productID: Int, manufacturer: String? = nil, product: String? = nil, serial: String? = nil) {
        self.vendorID = vendorID
        self.productID = productID
        self.manufacturer = manufacturer
        self.product = product
        self.serial = serial
    }

    /// D11: 저장된 식별 정보(self)가 후보 장치(candidate)와 같은 장치인가.
    /// 시리얼이 저장돼 있으면 VID + PID + 시리얼, 없으면 VID + PID + 제품명.
    public func matches(_ candidate: DeviceIdentity) -> Bool {
        guard vendorID == candidate.vendorID, productID == candidate.productID else { return false }
        if let serial {
            return candidate.serial == serial
        }
        return candidate.product == product
    }
}

/// 물리 장치 묶음의 기준이 된 값.
public enum GroupKey: Sendable, Hashable, CustomStringConvertible {
    /// 조상 IOUSBHostDevice의 registry ID
    case usbDevice(UInt64)
    /// IOUSBHostDevice를 찾지 못했을 때: VID, PID, LocationID
    case location(vendorID: Int, productID: Int, locationID: Int)
    /// 둘 다 없으면 인터페이스 하나가 장치 하나
    case single(UInt64)

    public var description: String {
        switch self {
        case .usbDevice(let id): "IOUSBHostDevice 0x" + String(id, radix: 16)
        case .location(let v, let p, let l): "VID 0x\(String(v, radix: 16)) PID 0x\(String(p, radix: 16)) LocationID 0x\(String(l, radix: 16))"
        case .single(let id): "단독 인터페이스 0x" + String(id, radix: 16)
        }
    }
}

/// 물리 장치 하나(인터페이스 묶음).
public struct PhysicalDevice: Sendable, Equatable {
    public var key: GroupKey
    /// 인식된 순서(sequence) 오름차순
    public var interfaces: [HIDInterfaceInfo]

    public init(key: GroupKey, interfaces: [HIDInterfaceInfo]) {
        self.key = key
        self.interfaces = interfaces.sorted { $0.sequence < $1.sequence }
    }

    public var firstSequence: Int { interfaces.first?.sequence ?? Int.max }
    public var keyboardInterface: HIDInterfaceInfo? { interfaces.first { $0.isKeyboard } }
    public var vendorInterface: HIDInterfaceInfo? { interfaces.first { $0.isVendorDefined } }

    /// D11 기본 필터: 키보드 인터페이스와 벤더 정의 인터페이스(usage page 0xFF00 이상)를 함께 가진 장치.
    public var isDefaultCandidate: Bool { keyboardInterface != nil && vendorInterface != nil }

    /// 식별 정보. 시리얼은 보고한 인터페이스가 하나라도 있으면 그 값, 없으면 nil.
    public var identity: DeviceIdentity {
        let first = interfaces[0]
        return DeviceIdentity(
            vendorID: first.vendorID, productID: first.productID,
            manufacturer: first.manufacturer, product: first.product,
            serial: interfaces.lazy.compactMap { $0.serial }.first { !$0.isEmpty })
    }
}

public enum DeviceGrouping {
    public static func key(for interface: HIDInterfaceInfo) -> GroupKey {
        if let usb = interface.usbDeviceRegistryID { return .usbDevice(usb) }
        if let location = interface.locationID {
            return .location(vendorID: interface.vendorID, productID: interface.productID, locationID: location)
        }
        return .single(interface.registryID)
    }

    /// 인터페이스를 물리 장치 단위로 묶는다. 결과는 먼저 인식된 장치부터.
    public static func group(_ interfaces: [HIDInterfaceInfo]) -> [PhysicalDevice] {
        var order: [GroupKey] = []
        var buckets: [GroupKey: [HIDInterfaceInfo]] = [:]
        for interface in interfaces {
            let key = key(for: interface)
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(interface)
        }
        return order.map { PhysicalDevice(key: $0, interfaces: buckets[$0] ?? []) }
            .sorted { $0.firstSequence < $1.firstSequence }
    }
}

/// 저장된 식별 정보로 선택 장치를 찾은 결과.
public struct DeviceResolution: Sendable, Equatable {
    /// 먼저 인식된 1대. 없으면 선택 장치 미연결(설계 7장).
    public var selected: PhysicalDevice?
    /// 같은 식별 정보로 일치한 물리 장치 수. 2 이상이면 경고(설계 7장).
    public var matchCount: Int

    public var hasDuplicates: Bool { matchCount > 1 }
}

public enum DeviceMatching {
    public static func resolve(match: DeviceIdentity?, among devices: [PhysicalDevice]) -> DeviceResolution {
        guard let match else { return DeviceResolution(selected: nil, matchCount: 0) }
        let matched = devices.filter { match.matches($0.identity) }
        let first = matched.min { $0.firstSequence < $1.firstSequence }
        return DeviceResolution(selected: first, matchCount: matched.count)
    }

    /// 선택 장치의 인터페이스를 EventSuppressor가 쓰는 A/B registry ID로 바꾼다(D1, F12).
    /// A = 키보드 인터페이스, B = 벤더 정의 인터페이스.
    public static func registryIDs(for device: PhysicalDevice?) -> KeypadRegistryIDs {
        guard let device else { return KeypadRegistryIDs() }
        func ids(_ info: HIDInterfaceInfo?) -> InterfaceIDs {
            guard let info else { return InterfaceIDs() }
            return InterfaceIDs(device: info.registryID, eventServices: info.eventServiceIDs.sorted())
        }
        return KeypadRegistryIDs(a: ids(device.keyboardInterface), b: ids(device.vendorInterface))
    }
}
