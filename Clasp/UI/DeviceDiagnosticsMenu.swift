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

        Button("LED 전부 끄기") { model.turnAllLEDsOff() }
            .disabled(model.connectionState != .ready)
    }
}
#endif
