//
//  KeypadInputModel+DeviceSelection.swift
//  Clasp
//

import ClaspDevice
import Foundation
import OSLog

/// 장치 선택 화면(D11, 8.4)이 쓰는 응답 확인과 장치 전환.
extension KeypadInputModel {
    enum DeviceUseResult: Equatable {
        /// 전환했다. created = 설정에 새 장치 항목을 만들었다.
        case switched(created: Bool)
        /// 이미 쓰는 같은 장치라 전환하지 않았다.
        case unchanged
        case failed(String)
    }

    /// 응답 확인(F11): 고른 장치의 벤더 인터페이스에만 제품명 요청을 보낸다. 목록의 다른 장치에는 아무것도 보내지 않는다.
    ///
    /// 채널 처리: 활성 드라이버가 같은 인터페이스를 이미 열고 있으면(IOHIDDevice의 입력 콜백이 하나뿐이라 두 번 열면 서로 덮어쓴다)
    /// 그 채널로 요청을 한 번 더 보낸다. 그 외에는 임시 채널을 열어 요청 한 건을 보내고 곧바로 닫는다.
    func checkResponse(of device: PhysicalDevice, driverID: String) async -> SayoDevice6x4F.ResponseCheck {
        guard !isTerminating else { return .busy }
        guard driverID == SayoDevice6x4F.driverID else { return .noResponse }
        guard let vendor = device.vendorInterface, let interface = catalog.interface(handle: vendor.handle) else {
            Logger.device.warning("응답 확인: 벤더 정의 인터페이스가 없어 요청을 보내지 않음")
            return .noResponse
        }
        Logger.device.info("응답 확인 시작(장치 선택): \(device.identity.product ?? "(제품명 없음)", privacy: .public)")
        if let driver, driver.interfaceHandle == vendor.handle, driver.hasOpenChannel {
            return await driver.confirmResponse()
        }
        return await SayoDevice6x4F.probeResponse(transport: transport, interface: interface)
    }

    /// "이 장치 사용". 같은 장치 판단과 새 항목 생성(DeviceSelection), 저장, 전환까지 한다.
    /// 전환 순서: 저장 → 이전 장치 키 이벤트 끊기 → 이전 장치 24키 000000(Save 없음) → 연결 닫기 →
    /// Coordinator의 LED 바인딩을 새 장치 것으로 → DeviceCatalog match 교체(EventSuppressor 대상 ID도 새 장치로) →
    /// 새 장치 연결(6.5) → 연결되면 전체 LED 동기화(일시 정지 중이면 끈 채, Q3).
    func useDevice(_ device: PhysicalDevice, driverID: String) async -> DeviceUseResult {
        guard !isTerminating else { return .failed("앱을 종료하는 중입니다") }
        guard !deviceSwitching else { return .failed("장치를 전환하는 중입니다") }
        deviceSwitching = true
        defer { deviceSwitching = false }

        let plan = DeviceSelection.plan(config: coordinator.config, identity: device.identity, driver: driverID)
        switch plan {
        case .unchanged:
            // 같은 장치를 다시 고르면 전환하지 않는다. 다만 응답 없음·열기 실패로 멈춰 있었다면 연결을 다시 시도한다.
            if let driver, driver.state != .ready, driver.state != .connecting {
                Logger.device.info("같은 장치 다시 선택: 연결 재시도(상태 \(self.stateText(driver.state), privacy: .public))")
                dropDriver(reason: "같은 장치 다시 선택")
                reconcileDriver()
                refresh()
            } else {
                Logger.device.info("같은 장치 다시 선택: 전환하지 않음")
            }
            return .unchanged
        case .switchTo(let next, let deviceId, let created):
            guard coordinator.saveDeviceSelection(next) else {
                return .failed(coordinator.canSaveConfig ? "설정 파일에 저장하지 못했습니다(메뉴의 설정 파일 알림 참고)" : "설정 파일 보호 중이라 저장하지 않았습니다")
            }
            Logger.device.info("장치 전환 시작 id=\(deviceId, privacy: .public) \(created ? "(새 항목)" : "(기존 항목)", privacy: .public)")
            if let old = driver {
                old.onKeyEvent = nil  // 전환하는 동안 이전 장치의 키가 새 장치의 바인딩으로 실행되지 않게
                if old.state == .ready { await coordinator.turnOffAndDetachForSwitch() }
            }
            guard !isTerminating else { return .failed("앱을 종료하는 중입니다") }
            dropDriver(reason: "장치 전환")
            coordinator.activateActiveDeviceBindings()
            if let match = coordinator.activeDevice?.match {
                catalog.match = match  // 바뀌면 catalogDidChange → reconcileDriver가 새 장치를 연결한다
            }
            reconcileDriver()  // match가 같아 알림이 없었던 경우의 안전망(이미 연결을 시작했으면 아무것도 안 함)
            refresh()
            return .switched(created: created)
        }
    }

    /// 현재 드라이버의 연결을 닫고 비운다(장치 해제와 같은 경로: 쓰지 않음, ledState 무효화는 disconnect).
    private func dropDriver(reason: String) {
        guard let driver else { return }
        Logger.device.info("드라이버 연결 종료(\(reason, privacy: .public))")
        coordinator.deviceGone()
        driver.disconnect()
        self.driver = nil
    }
}
