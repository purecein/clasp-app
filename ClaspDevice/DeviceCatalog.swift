//
//  DeviceCatalog.swift
//  ClaspDevice
//

import Foundation
import OSLog

/// D11: 연결된 HID 인터페이스를 물리 장치 단위로 묶어 후보 목록을 만들고, 저장된 식별 정보로 선택 장치를 찾는다.
/// 선택 장치 인터페이스의 IOHIDEventService registry ID를 EventSuppressor가 읽는 `idStore`에 넣는다(D1, F12).
/// 후보 장치에는 아무것도 보내지 않는다(열지도 않는다). 순수 판단은 DeviceModels.swift.
@MainActor
public final class DeviceCatalog {
    /// EventSuppressor가 읽는 선택 장치의 registry ID. 선택 장치가 없거나 해제되면 비운다(D1: 연결 때마다 새로 찾고 해제 때 지움).
    public let idStore = KeypadIDStore()

    /// 저장된 식별 정보(설정 파일의 devices[].match). 바꾸면 선택 장치를 다시 찾는다.
    public var match: DeviceIdentity? {
        didSet { if oldValue != match { update(reason: "match 변경") } }
    }

    /// 인터페이스 묶음, 인식 순서. 기본 필터 적용 전 전체.
    public private(set) var devices: [PhysicalDevice] = []
    public private(set) var resolution = DeviceResolution(selected: nil, matchCount: 0)

    /// 목록·선택 장치가 바뀔 때(이벤트 서비스 ID 변경 포함)
    public var onChange: (() -> Void)?

    private let transport: HIDTransport
    private var lastLoggedSummary = ""

    public init(transport: HIDTransport) {
        self.transport = transport
        transport.onAttach = { [weak self] _ in self?.update(reason: "연결") }
        transport.onDetach = { [weak self] _ in self?.update(reason: "해제") }
        transport.onEventServiceAppeared = { [weak self] in self?.rescanSelected(reason: "이벤트 서비스 등장") }
    }

    /// D11 기본 필터를 통과한 후보 장치("모든 HID 장치 보기"는 `devices` 전체).
    public var candidates: [PhysicalDevice] { devices.filter(\.isDefaultCandidate) }
    public var selected: PhysicalDevice? { resolution.selected }

    /// 선택 장치에서 쓸 벤더 인터페이스(드라이버가 여는 대상).
    public func interface(handle: UInt) -> HIDInterface? {
        transport.connectedInterfaces.first { $0.info.handle == handle }
    }

    /// 선택 장치의 이벤트 서비스 ID를 다시 계산한다(잠자기에서 깨어난 뒤 등 안전망).
    public func rescanSelected(reason: String) {
        guard let selected else { return }
        let changed = transport.rescanEventServices(of: selected.interfaces.map(\.handle))
        if !changed.isEmpty {
            Logger.device.info("이벤트 서비스 갱신(\(reason, privacy: .public))")
            update(reason: "이벤트 서비스 변경")
        } else {
            Logger.device.info("이벤트 서비스 재확인(\(reason, privacy: .public)): 변화 없음 \(self.idsDescription(), privacy: .public)")
        }
    }

    // MARK: 갱신

    private func update(reason: String) {
        devices = DeviceGrouping.group(transport.connectedInterfaces.map(\.info))
        let previous = resolution
        resolution = DeviceMatching.resolve(match: match, among: devices)
        let ids = DeviceMatching.registryIDs(for: resolution.selected)
        idStore.set(ids)

        if resolution.hasDuplicates, previous.matchCount != resolution.matchCount {
            Logger.device.warning("같은 식별 정보의 장치가 \(self.resolution.matchCount, privacy: .public)대 연결됨. 먼저 인식된 1대만 사용합니다")
        }
        logSummary(reason: reason)
        onChange?()
    }

    /// 후보 장치와 선택 장치를 device 로그에 남긴다(변화가 있을 때만).
    private func logSummary(reason: String) {
        let lines = candidates.flatMap { DeviceDescription.lines(for: $0) }
        let selectedText = resolution.selected.map { "선택 장치: " + $0.key.description } ?? "선택 장치 없음(미연결)"
        let summary = (lines + [selectedText, idsDescription()]).joined(separator: "\n")
        guard summary != lastLoggedSummary else { return }
        lastLoggedSummary = summary
        Logger.device.info("장치 목록 갱신(\(reason, privacy: .public)) 후보 \(self.candidates.count, privacy: .public)개\n\(summary, privacy: .public)")
    }

    private func idsDescription() -> String {
        let ids = idStore.ids
        return "suppressor ids A.device=\(hex(ids.a.device)) A.events=\(hexList(ids.a.eventServices)) B.device=\(hex(ids.b.device)) B.events=\(hexList(ids.b.eventServices))"
    }
}

/// 장치 정보 표시(메뉴와 device 로그가 같은 문장을 쓴다).
public enum DeviceDescription {
    public static func lines(for device: PhysicalDevice) -> [String] {
        let id = device.identity
        var result = [
            "\(id.product ?? "(제품명 없음)") / 제조사 \(id.manufacturer ?? "-") / VID 0x\(String(id.vendorID, radix: 16)) PID 0x\(String(id.productID, radix: 16))",
            "시리얼: " + (id.serial.map { "보고함 \($0)" } ?? "보고 안 함"),
            "묶음 기준: \(device.key)",
        ]
        for interface in device.interfaces {
            result.append(
                "  인터페이스 page=0x\(String(interface.usagePage, radix: 16)) usage=\(interface.usage)"
                + " 장치 \(hex(interface.registryID)) 이벤트 \(hexList(interface.eventServiceIDs))"
                + " 위치 \(interface.locationID.map { "0x" + String($0, radix: 16) } ?? "-")")
        }
        return result
    }
}
