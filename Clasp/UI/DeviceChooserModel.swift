//
//  DeviceChooserModel.swift
//  Clasp
//

import AppKit
import ClaspDevice
import Observation
import OSLog

/// 장치 선택 화면의 상태(설계 8.4, D11). 이 화면의 버튼은 누르는 즉시 실행한다(Q4의 저장 버튼과 무관).
/// 장치를 고르고 드라이버가 정해지면 응답 확인(F11)을 그 장치에만 보낸다.
@MainActor
@Observable
final class DeviceChooserModel {
    enum Check: Equatable {
        case idle
        case checking
        case confirmed
        case noResponse
        case openFailed(code: Int32)
        case busy

        /// 응답을 확인하지 못한 상태(그래도 쓸지 물어야 한다)
        var isFailure: Bool {
            switch self {
            case .noResponse, .openFailed: true
            default: false
            }
        }
    }

    @ObservationIgnored let keypad: KeypadInputModel
    @ObservationIgnored let settings: SettingsModel

    /// "모든 HID 장치 보기"(D11). 끄면 기본 필터. 목록에서 사라지는 선택은 해제한다.
    var showAll = false {
        didSet {
            if let key = selectedKey, !listed.contains(where: { $0.key == key }) { select(nil) }
        }
    }
    private(set) var selectedKey: GroupKey?
    private(set) var driverID: String?
    private(set) var driverSuggested = false
    private(set) var check: Check = .idle
    private(set) var message: String?
    private(set) var working = false
    @ObservationIgnored private var checkToken = 0

    init(keypad: KeypadInputModel, settings: SettingsModel) {
        self.keypad = keypad
        self.settings = settings
    }

    var listed: [PhysicalDevice] { DeviceListing.list(keypad.allDevices, showAll: showAll) }
    var selectedDevice: PhysicalDevice? { selectedKey.flatMap { key in keypad.allDevices.first { $0.key == key } } }
    var sameIdentityCount: Int { selectedDevice.map { DeviceListing.sameIdentityCount(as: $0, in: keypad.allDevices) } ?? 0 }
    var drivers: [DriverOption] { DriverCatalog.all }
    /// 지금 사용 중인 장치인가(목록의 "사용 중" 배지)
    func isInUse(_ device: PhysicalDevice) -> Bool { device.key == keypad.selectedDeviceKey }

    /// 화면이 나타날 때: 처음 상태로 되돌리고, 사용 중인 장치가 연결돼 있으면 그것을 고른 상태로 시작한다(없으면 사용자가 고른다).
    func prepare() {
        showAll = false
        working = false
        select(keypad.selectedDeviceKey.flatMap { key in listed.contains { $0.key == key } ? key : nil })
    }

    func select(_ key: GroupKey?) {
        selectedKey = key
        message = nil
        if let device = selectedDevice, let suggestion = DriverCatalog.suggested(for: device.identity) {
            driverID = suggestion.id
            driverSuggested = true
        } else {
            driverID = nil
            driverSuggested = false
        }
        runCheck()
    }

    func setDriver(_ id: String?) {
        driverID = id
        driverSuggested = false
        message = nil
        runCheck()
    }

    /// 응답 확인(F11). 장치와 드라이버가 모두 정해졌을 때만 보낸다.
    func runCheck() {
        checkToken += 1
        let token = checkToken
        guard let device = selectedDevice, let driverID else {
            check = .idle
            return
        }
        check = .checking
        Task { [keypad] in
            let result = await keypad.checkResponse(of: device, driverID: driverID)
            guard token == self.checkToken else { return }  // 그 사이 다른 장치·드라이버를 골랐으면 버린다
            switch result {
            case .confirmed: self.check = .confirmed
            case .noResponse: self.check = .noResponse
            case .openFailed(let code): self.check = .openFailed(code: code)
            case .busy: self.check = .busy
            }
        }
    }

    var checkText: String {
        switch check {
        case .idle: "장치와 드라이버를 고르면 확인합니다"
        case .checking: "확인 중…"
        case .confirmed: "응답 확인됨 · 제품명 \"\(SayoDevice6x4F.expectedProductName)\""
        case .noResponse: "응답 없음 · 이 드라이버와 맞지 않는 장치일 수 있습니다"
        case .openFailed(let code):
            code == Int32(bitPattern: 0xe00002c5)
                ? "열 수 없음(0xe00002c5) · Karabiner-Elements에서 이 키패드의 Modify events를 끄세요"
                : "열 수 없음(0x" + String(UInt32(bitPattern: code), radix: 16) + ")"
        case .busy: "이 장치가 연결 중입니다. 잠시 뒤 다시 확인하세요"
        }
    }

    var canUse: Bool {
        selectedDevice != nil && driverID != nil && check != .checking && check != .busy && !working && !keypad.deviceSwitching
    }

    // MARK: 이 장치 사용

    /// "이 장치 사용". 응답을 확인하지 못했으면 그래도 쓸지 묻고(7장), 저장 안 한 키 편집이 있고 장치가 바뀌면 먼저 묻는다(Q4).
    func requestUse() {
        guard canUse, let device = selectedDevice, let driverID, let window = settings.window else { return }
        if check.isFailure {
            let alert = NSAlert()
            alert.messageText = "응답을 확인하지 못했습니다"
            alert.informativeText = "이 장치는 \"\(DriverCatalog.option(id: driverID)?.title ?? driverID)\" 드라이버에 응답하지 않았습니다. 그래도 사용하면 키 입력·LED 제어가 동작하지 않을 수 있습니다. 그래도 이 장치를 사용할까요?"
            alert.addButton(withTitle: "그래도 사용")
            alert.addButton(withTitle: "취소")
            alert.beginSheetModal(for: window) { [weak self] response in
                MainActor.assumeIsolated {
                    if response == .alertFirstButtonReturn { self?.askDraftThenUse(device, driverID, window: window) }
                }
            }
        } else {
            askDraftThenUse(device, driverID, window: window)
        }
    }

    private func askDraftThenUse(_ device: PhysicalDevice, _ driverID: String, window: NSWindow) {
        let switching = DeviceSelection.plan(config: keypad.coordinator.config, identity: device.identity, driver: driverID) != .unchanged
        if switching, settings.hasChanges {
            settings.askBeforeLeaving(in: window) { [weak self] leave in
                if leave { self?.use(device, driverID) }  // 저장 실패·입력 오류면 머문다(하단에 이유 표시)
            }
        } else {
            use(device, driverID)
        }
    }

    private func use(_ device: PhysicalDevice, _ driverID: String) {
        working = true
        message = nil
        Task { [keypad, settings] in
            let result = await keypad.useDevice(device, driverID: driverID)
            self.working = false
            switch result {
            case .switched(let created):
                Logger.ui.info("장치 선택: 전환 완료\(created ? "(새 항목)" : "", privacy: .public)")
                settings.deviceSwitched()
            case .unchanged:
                settings.closeDeviceChooser()
            case .failed(let reason):
                self.message = reason
            }
        }
    }
}
