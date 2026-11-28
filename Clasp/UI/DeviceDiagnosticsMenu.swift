//
//  DeviceDiagnosticsMenu.swift
//  Clasp
//

#if DEBUG
import ClaspDevice
import SwiftUI

/// 장치 진단 메뉴(개발용, DEBUG 한정). 장치 선택은 설정 창의 장치 선택 화면(P7c)이 맡는다. 경고 줄은 일반 메뉴(MenuBarContent)가 보여 준다.
struct DeviceDiagnosticsMenu: View {
    @Bindable var model: KeypadInputModel

    var body: some View {
        Text(model.deviceSummary)
        Text(model.stateText(model.connectionState))

        Text("LED: " + model.ledSummary)

        Menu("장치 정보") {
            if model.deviceInfoLines.isEmpty {
                Text("후보 장치 없음")
            }
            ForEach(Array(model.deviceInfoLines.enumerated()), id: \.offset) { _, line in
                Text(line)
            }
            Divider()
            Button("device 로그에 남기기") { model.logDeviceInfo() }
        }

        Menu("LED 시험") {
            Picker("Key ID", selection: $model.ledTestKeyID) {
                ForEach(0..<24, id: \.self) { Text("Key ID \($0)").tag($0) }
            }
            Picker("색", selection: $model.ledTestColor) {
                ForEach(LEDTestColor.all) { Text($0.name).tag($0) }
            }
            Button("적용") { model.runLEDTest() }
            Text(model.ledTestResult)
            Divider()
            Button("응답 63바이트를 로그에 남기기") { model.captureResponses(withLEDWrite: false) }
        }
        .disabled(model.connectionState != .ready)

        // P7f "LED 프레임 읽기": 키 하나 또는 24키 전부 [23]~[29] + 63바이트를 led 로그에 남긴다(읽기만).
        Menu("LED 프레임 읽기") {
            Picker("Key ID", selection: $model.ledTestKeyID) {
                ForEach(0..<24, id: \.self) { Text("Key ID \($0)").tag($0) }
            }
            Button("이 키 읽기") { model.readLEDFrames(allKeys: false) }
            Button("24키 전부 읽기") { model.readLEDFrames(allKeys: true) }
            Text("[23]~[29] 파싱 + 63바이트를 led 로그에 남김")
        }
        .disabled(model.connectionState != .ready)

        // P7f "LED 효과 시험": Key ID, 색(RRGGBB/기존 팔레트), Light Mode(F17), Trigger(0~8), 켜짐·꺼짐 시간(8ms) 입력 → 그 키에 쓴다(Save 없음).
        Menu("LED 효과 시험") {
            Picker("Key ID", selection: $model.ledTestKeyID) {
                ForEach(0..<24, id: \.self) { Text("Key ID \($0)").tag($0) }
            }
            Picker("색", selection: $model.ledTestColor) {
                ForEach(LEDTestColor.all) { Text($0.name).tag($0) }
            }
            TextField("RRGGBB (비우면 팔레트 색)", text: $model.ledTestCustomHex)
            Picker("Light Mode", selection: $model.ledTestLightMode) {
                ForEach(F17LightMode.all) { Text("\($0.name) (\($0.value))").tag($0.value) }
            }
            Picker("Trigger", selection: $model.ledTestTrigger) {
                ForEach(F17Trigger.all) { Text("\($0.name) (\($0.value))").tag($0.value) }
            }
            Stepper("켜짐 시간 \(model.ledTestOnTime)×8ms", value: $model.ledTestOnTime, in: 0...255)
            Stepper("꺼짐 시간 \(model.ledTestOffTime)×8ms", value: $model.ledTestOffTime, in: 0...255)
            Button("쓰기") { model.runLEDEffectTest() }
            Button("재동기화") { model.requestLEDResync() }
            Text(model.ledTestResult)
        }
        .disabled(model.connectionState != .ready)

        // P7f "pressFlash 후보 순서대로 쓰기": 8개 조합 순환, 현재 조합 번호 표시, "다음 후보". 현재 켜짐 색 유지, 속도 비트 보존, Save 없음.
        Menu("pressFlash 후보 순서대로 쓰기") {
            Picker("Key ID", selection: $model.pressFlashKeyID) {
                ForEach(0..<24, id: \.self) { Text("Key ID \($0)").tag($0) }
            }
            if let current = model.pressFlashCurrent {
                Text("현재 조합 \(current.number)/\(model.pressFlashCandidates.count): \(current.lightModeName)(\(current.lightMode)) + \(current.triggerName)(\(current.trigger))")
            }
            Button("이 조합 쓰기") { model.pressFlashWriteCurrent() }
            Button("다음 후보") { model.pressFlashNext() }
            Button("재동기화") { model.requestLEDResync() }
            Text(model.pressFlashResult)
        }
        .disabled(model.connectionState != .ready)

        Button("LED 전부 끄기") { model.turnAllLEDsOff() }
            .disabled(model.connectionState != .ready)
    }
}
#endif

/// F17 Light Mode 값표(설계 F17, [조사]). 알려진 값 이름 + 번호.
struct F17LightMode: Identifiable {
    let name: String
    let value: UInt8
    var id: UInt8 { value }
    static let all: [F17LightMode] = [
        F17LightMode(name: "Static", value: 0),
        F17LightMode(name: "Indicator", value: 1),
        F17LightMode(name: "Breathing", value: 2),
        F17LightMode(name: "Breathing Once", value: 3),
        F17LightMode(name: "Wave", value: 4),
        F17LightMode(name: "Switch", value: 6),
        F17LightMode(name: "Switch Once", value: 7),
        F17LightMode(name: "Blink", value: 8),
        F17LightMode(name: "Blink Once", value: 9),
        F17LightMode(name: "Fade out", value: 14),
        F17LightMode(name: "Fade In", value: 15),
    ]
}

/// F17 Trigger Event 값표(설계 F17, [조사]).
struct F17Trigger: Identifiable {
    let name: String
    let value: UInt8
    var id: UInt8 { value }
    static let all: [F17Trigger] = [
        F17Trigger(name: "None", value: 0),
        F17Trigger(name: "Press Light Up", value: 1),
        F17Trigger(name: "Release Light Up", value: 2),
        F17Trigger(name: "Press Fade In", value: 3),
        F17Trigger(name: "Release Fade In", value: 4),
        F17Trigger(name: "Press Next Color", value: 5),
        F17Trigger(name: "Release Next Color", value: 6),
        F17Trigger(name: "Script Running", value: 7),
        F17Trigger(name: "Script Stop", value: 8),
    ]
}
