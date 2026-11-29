//
//  ActionEditorView.swift
//  Clasp
//

import AppKit
import SwiftUI

/// 키 조합 기록. 창 안 로컬 키 모니터(NSEvent.addLocalMonitorForEvents)로 다음 keyDown 하나를 받는다.
/// 모니터는 이 앱이 받는 이벤트만 본다(전역 모니터 아님, 입력 모니터링 권한 불필요). 기록 중 눌린 키는 창에서 소비한다.
/// Esc는 기록을 취소한다. KeyCodeTable이 모르는 키(영문자·숫자 외)는 거부하고 안내를 남긴다.
@MainActor
@Observable
final class KeyComboRecorderSession {
    enum Target: Equatable { case single, step(Int) }
    private(set) var target: Target?
    private(set) var message: String?
    @ObservationIgnored private var monitor: Any?
    @ObservationIgnored private var onCombo: ((Target, KeyCombo) -> Void)?

    func start(_ target: Target, onCombo: @escaping (Target, KeyCombo) -> Void) {
        stop()
        self.target = target
        self.onCombo = onCombo
        message = nil
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let code = event.keyCode
            let flags = event.modifierFlags
            let consumed = MainActor.assumeIsolated { self?.handle(keyCode: code, flags: flags) ?? false }
            return consumed ? nil : event
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        target = nil
        onCombo = nil
    }

    /// 이벤트를 소비했으면 true
    private func handle(keyCode: UInt16, flags f: NSEvent.ModifierFlags) -> Bool {
        guard let target else { return false }
        if keyCode == 53 {  // Esc
            stop()
            return true
        }
        switch KeyComboRecorder.record(keyCode: keyCode, command: f.contains(.command), option: f.contains(.option),
                                       shift: f.contains(.shift), control: f.contains(.control)) {
        case .combo(let combo):
            onCombo?(target, combo)
            stop()
        case .unsupported:
            message = "지원하지 않는 키입니다(영문자·숫자 키와 ⌘⌥⇧⌃ 조합만). 다시 누르세요"
        }
        return true
    }
}

/// 동작 종류별 편집 영역(화면 설계 8절).
struct ActionEditorView: View {
    @Bindable var model: SettingsModel
    let edit: KeyEdit
    @State private var recorder = KeyComboRecorderSession()
    @State private var pickerOpen = false
    @State private var picker = MenuPickerModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch edit.action.kind {
            case .none:
                Text("동작 없음: 이 키는 동작이 생길 때까지 LED가 꺼져 있습니다").font(.caption).foregroundStyle(.secondary)
            case .keystroke: keystroke
            case .keySequence: sequence
            case .menu: menu
            case .activateApp:
                VStack(alignment: .leading, spacing: 4) {
                    Text("꺼져 있으면 대상 앱을 실행합니다")
                    Text("뒤에 있거나 숨겨져 있으면 앞으로 가져옵니다")
                    Text("이미 앞에 있으면 그대로 둡니다")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            if edit.action.kind != .activateApp, let message = recorder.message {
                Text(message).font(.caption).foregroundStyle(.red)
            }
            if let note = edit.action.incompleteNote { Text(note).font(.caption).foregroundStyle(.orange) }
        }
        .onChange(of: model.selectedKey) { recorder.stop() }
        .onChange(of: edit.action.kind) { recorder.stop() }
        .onDisappear { recorder.stop() }
    }

    // MARK: 키 조합

    private var keystroke: some View {
        HStack {
            Text(edit.action.combo.map { ActionSpec.comboText($0) } ?? "미지정")
                .font(.system(.title3, design: .monospaced))
                .frame(minWidth: 90, alignment: .leading)
            recordButton(.single)
            Spacer()
        }
    }

    private func recordButton(_ target: KeyComboRecorderSession.Target) -> some View {
        Group {
            if recorder.target == target {
                Button("키를 누르세요…(Esc 취소)") { recorder.stop() }
            } else {
                Button("기록") {
                    recorder.start(target) { t, combo in
                        switch t {
                        case .single: model.edit?.action.combo = combo
                        case .step(let i):
                            if model.edit?.action.steps.indices.contains(i) == true { model.edit?.action.steps[i].combo = combo }
                        }
                    }
                }
            }
        }
        .help("일반 키보드로 누른 조합을 기록합니다")
    }

    // MARK: 키 순서

    private var sequence: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(edit.action.steps.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 4) {
                    if i > 0 {
                        HStack(spacing: 4) {
                            Text("↓ 지연").font(.caption).foregroundStyle(.secondary)
                            TextField("\(ActionSpec.defaultStepDelayMs)", text: delayBinding(i))
                                .textFieldStyle(.roundedBorder).frame(width: 64)
                            Text("ms").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        Text("\(i + 1)").font(.caption).foregroundStyle(.secondary).frame(width: 16)
                        Text(edit.action.steps[i].combo.map { ActionSpec.comboText($0) } ?? "미지정")
                            .font(.system(.body, design: .monospaced)).frame(minWidth: 70, alignment: .leading)
                        recordButton(.step(i))
                        Spacer()
                        Button { model.edit?.action.steps.swapAt(i, i - 1) } label: { Image(systemName: "chevron.up") }
                            .disabled(i == 0)
                        Button { model.edit?.action.steps.swapAt(i, i + 1) } label: { Image(systemName: "chevron.down") }
                            .disabled(i == edit.action.steps.count - 1)
                        Button { recorder.stop(); model.edit?.action.steps.remove(at: i) } label: { Image(systemName: "xmark") }
                    }
                }
            }
            Button("+ 단계 추가") { model.edit?.action.steps.append(StepEdit()) }
            Text("지연 칸을 비우면 기본 \(ActionSpec.defaultStepDelayMs) ms(첫 단계는 0)").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func delayBinding(_ i: Int) -> Binding<String> {
        Binding(get: { model.edit?.action.steps.indices.contains(i) == true ? model.edit!.action.steps[i].delayText : "" },
                set: { if model.edit?.action.steps.indices.contains(i) == true { model.edit?.action.steps[i].delayText = $0 } })
    }

    // MARK: 메뉴

    private var menu: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("메뉴 경로").font(.caption).foregroundStyle(.secondary)
            ForEach(edit.action.menuPath.indices, id: \.self) { i in
                HStack {
                    if i > 0 { Text("›").foregroundStyle(.secondary) }
                    TextField("메뉴 제목", text: menuBinding(i)).textFieldStyle(.roundedBorder)
                    Button { model.edit?.action.menuPath.remove(at: i) } label: { Image(systemName: "xmark") }
                        .disabled(edit.action.menuPath.count <= 1)
                }
            }
            HStack {
                Button("+ 단계 추가") { model.edit?.action.menuPath.append("") }
                Spacer()
                Button("앱 메뉴에서 고르기") {
                    picker = MenuPickerModel()
                    pickerOpen = true
                }
                .disabled(!model.menuPickerAvailability.isReady)
                .help(model.menuPickerAvailability.message ?? "대상 앱의 메뉴를 읽어 목록에서 고릅니다")
                .sheet(isPresented: $pickerOpen) {
                    if let app = edit.app {
                        MenuPickerView(model: picker, appName: app.name, bundleId: app.bundleId) { path in
                            model.edit?.action.menuPath = path
                            pickerOpen = false
                        } close: {
                            pickerOpen = false
                        }
                    }
                }
            }
            if let message = model.menuPickerAvailability.message {
                Text("앱 메뉴에서 고르기: \(message)").font(.caption).foregroundStyle(.secondary)
            }
            Text("앱에 보이는 메뉴 이름 그대로 입력합니다(앱 표시 언어). 대상 앱 실행 중일 때 사용. 메뉴 항목을 찾지 못하면 키 누름 표시에 실패로 표시됩니다")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func menuBinding(_ i: Int) -> Binding<String> {
        Binding(get: { model.edit?.action.menuPath.indices.contains(i) == true ? model.edit!.action.menuPath[i] : "" },
                set: { if model.edit?.action.menuPath.indices.contains(i) == true { model.edit?.action.menuPath[i] = $0 } })
    }
}
