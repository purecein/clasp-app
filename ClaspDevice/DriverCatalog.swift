//
//  DriverCatalog.swift
//  ClaspDevice
//

// 장치 선택 화면의 드라이버 목록과 자동 제안(순수). 근거: 설계 D11, F1.

/// 선택할 수 있는 드라이버 하나.
public struct DriverOption: Sendable, Equatable, Hashable, Identifiable {
    /// 설정 파일 devices[].driver 값
    public let id: String
    /// 화면에 보이는 이름
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

@MainActor
public enum DriverCatalog {
    /// 이번 버전의 드라이버는 SayoDevice 6x4F 하나(D11).
    public static let sayo6x4F = DriverOption(id: SayoDevice6x4F.driverID, title: "SayoDevice 6x4F  ·  6×4, 24키")
    public static let all: [DriverOption] = [sayo6x4F]

    public static func option(id: String) -> DriverOption? { all.first { $0.id == id } }

    /// D11: VID 0x8089 / PID 0x0008이면 6x4F 드라이버를 자동으로 제안한다. 다른 값이면 nil(사용자가 고른다).
    public static func suggested(for identity: DeviceIdentity) -> DriverOption? {
        identity.vendorID == SayoDevice6x4F.vendorID && identity.productID == SayoDevice6x4F.productID ? sayo6x4F : nil
    }
}
