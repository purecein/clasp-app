//
//  DeviceDiagnosticsMenu.swift
//  Clasp
//

import ClaspDevice
import SwiftUI

/// 장치 진단 메뉴(개발용, P3). 장치 선택은 설정 창의 장치 선택 화면(P7c)이 맡는다. 이 메뉴는 DevMenu와 함께 P7e에서 정리한다.
struct DeviceDiagnosticsMenu: View {
    @Bindable var model: KeypadInputModel

    var body: some View {
        Text(model.deviceSummary)
        Text(model.stateText(model.connectionState))
        if model.duplicateCount > 1 {
            Text("경고: 같은 식별 정보의 장치가 \(model.duplicateCount)대 연결됨(먼저 인식된 1대만 사용)")
        }
        if let warning = model.writeWarning {
            Text("경고: \(warning)")
        }
        ForEach(Array(model.coordinator.configIssues.enumerated()), id: \.offset) { _, issue in
            Text("경고: \(issue)")
        }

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
