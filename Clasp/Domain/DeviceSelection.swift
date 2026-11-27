//
//  DeviceSelection.swift
//  Clasp
//

import ClaspDevice

/// 장치 선택(D11)의 순수 판단: 같은 장치 찾기, 새 항목 id, 선택 결과 계산. 파일·장치에 쓰지 않는다.
nonisolated enum DeviceSelection {
    /// 선택 결과.
    enum Plan: Equatable {
        /// 이미 사용 중인 같은 장치·같은 드라이버. 전환하지 않는다.
        case unchanged
        /// 다른 장치(또는 드라이버)로 전환. `created`는 devices에 새 항목을 만들었는지.
        case switchTo(config: ClaspConfig, deviceId: String, created: Bool)
    }

    /// D11 같은 장치 판단: 저장된 match(시리얼이 있으면 VID+PID+시리얼, 없으면 VID+PID+제품명)로 대조한다.
    static func existingDevice(in config: ClaspConfig, matching identity: DeviceIdentity) -> DeviceConfig? {
        config.devices.first { $0.match.matches(identity) }
    }

    /// 새 항목의 id: "dev-N", N은 1부터 시작해 아직 쓰지 않은 가장 작은 정수.
    static func newDeviceID(existing: [String]) -> String {
        let used = Set(existing)
        var n = 1
        while used.contains("dev-\(n)") { n += 1 }
        return "dev-\(n)"
    }

    static func plan(config: ClaspConfig, identity: DeviceIdentity, driver: String) -> Plan {
        var next = config
        if let found = existingDevice(in: config, matching: identity) {
            if found.id == config.activeDeviceId, found.driver == driver { return .unchanged }
            // 기존 항목을 쓴다. match·keys·bindings는 그대로 둔다.
            guard let index = next.devices.firstIndex(where: { $0.id == found.id }) else { return .unchanged }
            next.devices[index].driver = driver
            next.activeDeviceId = found.id
            return .switchTo(config: next, deviceId: found.id, created: false)
        }
        let id = newDeviceID(existing: config.devices.map(\.id) + config.rejectedDevices.compactMap { $0.rejectedID })
        next.devices.append(DeviceConfig(id: id, driver: driver, match: identity))
        next.activeDeviceId = id
        return .switchTo(config: next, deviceId: id, created: true)
    }
}

nonisolated private extension RejectedEntry {
    /// 읽지 못해 제외한 장치 항목의 id(있으면). 새 id가 겹치지 않게 한다.
    var rejectedID: String? {
        if case .object(let o) = raw { o["id"]?.stringValue } else { nil }
    }
}
