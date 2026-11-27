//
//  DeviceListing.swift
//  ClaspDevice
//

// 장치 선택 화면이 쓰는 순수 판단: 후보 목록 필터, 인터페이스 표기, 같은 식별 정보 장치 수. 근거: 설계 D11, 7장.

public enum DeviceListing {
    /// 후보 목록. 기본은 D11 기본 필터(키보드 + 벤더 정의 인터페이스), showAll이면 인식된 모든 HID 장치.
    public static func list(_ devices: [PhysicalDevice], showAll: Bool) -> [PhysicalDevice] {
        showAll ? devices : devices.filter(\.isDefaultCandidate)
    }

    /// 선택한 장치와 같은 식별 정보(D11 같은 장치 판단)로 일치하는 연결 장치 수. 2 이상이면 경고(7장).
    public static func sameIdentityCount(as device: PhysicalDevice, in devices: [PhysicalDevice]) -> Int {
        DeviceMatching.resolve(match: device.identity, among: devices).matchCount
    }

    /// 인터페이스 한 줄 표기. 예: "키보드 0x01/0x06", "벤더 0xFF00/0x01"
    public static func label(for interface: HIDInterfaceInfo) -> String {
        let kind = interface.isKeyboard ? "키보드" : (interface.isVendorDefined ? "벤더" : "기타")
        return "\(kind) 0x\(hex2(interface.usagePage))/0x\(hex2(interface.usage))"
    }

    /// 묶음의 인터페이스 표기(" · "로 연결)
    public static func interfacesText(for device: PhysicalDevice) -> String {
        device.interfaces.map(label(for:)).joined(separator: " · ")
    }

    private static func hex2(_ value: Int) -> String {
        let text = String(value, radix: 16, uppercase: true)
        return text.count < 2 ? "0" + text : text
    }
}
