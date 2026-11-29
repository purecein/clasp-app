//
//  SettingsView.swift
//  Clasp
//

import AppKit
import ClaspDevice
import SwiftUI

extension Color {
    init(_ rgb: RGB) {
        self.init(red: Double(rgb.red) / 255, green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
    }
}

/// 설정 창 — 키 편집(설계 8.2, 화면 설계 3·5·8·9절).
/// 상단(장치 표시·장치 관리…·자리만 있는 버튼) / 좌측 6×4 격자 / 우측 키 하나 편집 / 하단 저장 영역.
struct SettingsView: View {
    let keypad: KeypadInputModel
    let accessibility: AccessibilityPermission
    @State private var model: SettingsModel
    @State private var chooser: DeviceChooserModel

    /// 격자 6행(84) + 행 간격 5×8 + 안내 문구·간격(약 28) + 위아래 여백 32 에 여유. 창은 이 값으로 열리고,
    /// 화면이 낮으면 창이 줄어들 수 있으며 그때는 격자·편집 영역이 스크롤된다.
    static let idealBodyHeight: CGFloat = 6 * 84 + 5 * 8 + 28 + 32 + 8
    /// 창 높이는 contentSize 방식이라 내용의 최소 높이로 정해진다. 그래서 최소 = 이상적 높이로 두어 상단·하단 바까지 항상 담고,
    /// 화면이 낮아 안 들어가면(상단·하단 바·배너 여유 260pt를 뺀 높이) 그만큼으로 줄여 격자·편집 영역을 스크롤시킨다.
    static var minBodyHeight: CGFloat {
        let screen = NSScreen.main?.visibleFrame.height ?? 900
        return min(idealBodyHeight, max(240, screen - 260))
    }

    init(keypad: KeypadInputModel, accessibility: AccessibilityPermission) {
        self.keypad = keypad
        self.accessibility = accessibility
        let settings = SettingsModel(coordinator: keypad.coordinator)
        _model = State(initialValue: settings)
        _chooser = State(initialValue: DeviceChooserModel(keypad: keypad, settings: settings))
    }

    var body: some View {
        VStack(spacing: 0) {
            if !accessibility.isTrusted { permissionBanner }
            if model.showsDeviceChooser {
                DeviceChooserView(model: chooser)
            } else if model.showsGeneral {
                GeneralSettingsView(coordinator: keypad.coordinator, settings: model)
            } else {
                editorBody
            }
        }
        .frame(minWidth: 960, idealWidth: 960)
        .background(SettingsWindowTracker(model: model, onShown: {
            accessibility.refresh()
            keypad.recheckPermissions(trigger: "설정 창 표시")
        }))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            accessibility.refresh()  // 폴링하지 않고 앱이 활성화될 때(시스템 설정에서 돌아올 때)만 다시 확인
        }
    }

    /// 키 편집 화면(상단 / 격자 / 편집 / 하단)
    private var editorBody: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            HStack(alignment: .top, spacing: 0) {
                // 격자: 화면이 낮아 창이 줄어들면 스크롤(상단·하단 바는 항상 보임)
                ScrollView {
                    KeyGridView(model: model)
                        .padding(16)
                }
                .frame(width: 600)
                Divider()
                if model.draft == nil {
                    Text("불러오는 중…")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Group {
                        if model.isMultiSelect {
                            BulkEditorView(model: model)
                        } else {
                            KeyEditorView(model: model)
                        }
                    }
                    .frame(minWidth: 380, maxWidth: 420)
                }
            }
            .frame(minHeight: Self.minBodyHeight, idealHeight: Self.idealBodyHeight)
            Divider()
            bottomBar
        }
    }

    private var permissionBanner: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text("손쉬운 사용 권한이 없어 동작 실행과 원래 키 입력 차단이 되지 않습니다")
                .font(.callout)
            Spacer()
            Button("시스템 설정 열기") { AccessibilityPermission.openSystemSettings() }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(Color.orange.opacity(0.18))
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("키 배치").font(.title3.bold())
            // 장치 표시를 누르면 장치 선택 화면(D11)
            Button { model.openDeviceChooser() } label: {
                HStack(spacing: 6) {
                    Circle().fill(keypad.connectionState == .ready ? Color.green : Color.gray).frame(width: 8, height: 8)
                    Text("\(model.deviceTitle) · \(keypad.connectionState == .ready ? "연결됨" : keypad.stateText(keypad.connectionState))")
                        .font(.callout)
                }
                .padding(.horizontal, 10).padding(.vertical, 4)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.4)))
            }
            .buttonStyle(.plain)
            .help("장치 선택 화면 열기")
            Button("장치 관리…") { model.openDeviceChooser() }
            // 앱 플러그인은 자리만(P7e)
            Button("앱 플러그인…") {}.disabled(true).help("P7e에서 제공")
            Button("일반…") { model.openGeneral() }
            Spacer()
        }
        .buttonStyle(.link)
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if model.hasChanges {
                Label("저장하지 않은 변경 있음", systemImage: "circle.fill")
                    .foregroundStyle(.orange)
                    .font(.callout)
            }
            if let problem = model.blockingProblem ?? model.saveMessage {
                Text(problem).font(.callout).foregroundStyle(.red)
            }
            if !keypad.coordinator.canSaveConfig {
                Text("설정 파일 보호 중이라 저장할 수 없습니다").font(.callout).foregroundStyle(.red)
            }
            Spacer()
            Button("취소") { model.cancel() }
                .disabled(!model.hasChanges)
            Button("저장") { model.save() }
                .keyboardShortcut(.defaultAction)
                .disabled(!model.canSave)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }
}
