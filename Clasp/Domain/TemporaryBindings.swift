//
//  TemporaryBindings.swift
//  Clasp
//

import ClaspDevice

/// 임시 하드코딩 바인딩. P6a에서 설정 파일로 바뀐다.
/// 색은 D10 팔레트의 "라벨이 잘 보이는 색"에서 앱마다 다른 계열로 골랐다(값은 초안, 장치에서 보고 확정).
/// - Lightroom Classic: 앰버 FF9A00 (노랑·앰버 계열)
/// - Logic Pro: 시안 00E5FF (시안 계열) — 앰버와 색상 계열이 멀어 한눈에 구분된다
/// Lightroom Key 4~7은 앱만 있고 동작이 없어(Q1) 색은 두되 꺼져야 한다.
enum TemporaryBindings {
    static let lightroom = "com.adobe.LightroomClassicCC7"
    static let logic = "com.apple.logic10"

    static let all: [LEDBinding] = {
        let amber = RGB(red: 0xff, green: 0x9a, blue: 0x00)
        let cyan = RGB(red: 0x00, green: 0xe5, blue: 0xff)
        var list: [LEDBinding] = []
        for key in 0...3 { list.append(LEDBinding(keyID: key, bundleId: lightroom, color: amber, hasAction: true)) }
        for key in 4...7 { list.append(LEDBinding(keyID: key, bundleId: lightroom, color: amber, hasAction: false)) }
        for key in 8...11 { list.append(LEDBinding(keyID: key, bundleId: logic, color: cyan, hasAction: true)) }
        return list
    }()
}
