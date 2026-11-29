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

/// 설정 창(설계 8.2 v0.25, 화면 설계 3~6-1절). 왼쪽 사이드바 + 오른쪽 내용 영역.
/// 사이드바: 키 배치(기본) / 장치 / 앱 플러그인 / 일반. 키 배치 화면: 상단(제목·장치 표시) / 6×4 격자 / 우측 키 상세 / 하단 저장 영역.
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

    /// 키 배치 화면 폭: 격자 600 + 구분선 1 + 키 상세 최소 380. 창 최소 폭은 이 값에서 **한 곳에서만** 계산한다
    /// (사이드바와 내용이 항상 창 안에 들어오게. 사이드바는 고정 폭이고 내용 영역만 줄어든다).
    static let gridWidth: CGFloat = 600
    static let detailMinWidth: CGFloat = 380
    static let contentMinWidth: CGFloat = gridWidth + 1 + detailMinWidth
    static let windowMinWidth: CGFloat = SettingsSidebar.width + 1 + contentMinWidth
    /// 상단 바·하단 바·구분선 몫. 모든 화면이 같은 높이를 갖게 해 화면을 바꿔도 창이 늘었다 줄지 않는다.
    static var windowMinHeight: CGFloat { minBodyHeight + 90 }

    init(keypad: KeypadInputModel, accessibility: AccessibilityPermission) {
        self.keypad = keypad
        self.accessibility = accessibility
        let settings = SettingsModel(coordinator: keypad.coordinator)
        _model = State(initialValue: settings)
        _chooser = State(initialValue: DeviceChooserModel(keypad: keypad, settings: settings))
    }

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(model: model, input: keypad.menuBarInput)
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
            Divider()
            VStack(spacing: 0) {
                if !accessibility.isTrusted { permissionBanner }
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(minWidth: Self.contentMinWidth, maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: Self.windowMinWidth, idealWidth: Self.windowMinWidth, minHeight: Self.windowMinHeight)
        .background(SettingsWindowTracker(model: model, onShown: {
            accessibility.refresh()
            keypad.recheckPermissions(trigger: "설정 창 표시")
        }))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            accessibility.refresh()  // 폴링하지 않고 앱이 활성화될 때(시스템 설정에서 돌아올 때)만 다시 확인
        }
    }

    @ViewBuilder private var content: some View {
        switch model.screen {
        case .keyLayout: editorBody
        case .device: DeviceChooserView(model: chooser)
        case .appPlugins: appPluginsPlaceholder
        case .general: GeneralSettingsView(coordinator: keypad.coordinator)
        }
    }

    /// 앱 플러그인 화면(8.5)은 L4에서 채운다. 지금은 안내만.
    private var appPluginsPlaceholder: some View {
        VStack(spacing: 8) {
            Image(systemName: SettingsScreen.appPlugins.symbolName).font(.largeTitle).foregroundStyle(.secondary)
            Text("앱 플러그인").font(.title3.bold())
            Text("아직 제공하지 않습니다").font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 키 배치 화면(상단 / 격자 / 키 상세 / 하단)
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
                .frame(width: Self.gridWidth)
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
                    .frame(minWidth: Self.detailMinWidth, maxWidth: 420)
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

    /// 키 배치 화면 상단: 제목 + 장치 표시(누르면 장치 화면, D11·8.4).
    private var topBar: some View {
        HStack(spacing: 12) {
            Text("키 배치").font(.title3.bold())
            Button { model.openDeviceChooser() } label: {
                HStack(spacing: 6) {
                    Circle().fill(keypad.connectionState == .ready ? Color.green : Color.gray).frame(width: 8, height: 8)
                    Text("\(model.deviceTitle) · \(keypad.connectionState == .ready ? "연결됨" : keypad.stateText(keypad.connectionState))")
                        .font(.callout)
                    Image(systemName: "chevron.down").font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10).padding(.vertical, 4)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.4)))
            }
            .buttonStyle(.plain)
            .help("장치 화면 열기")
            Spacer()
        }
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
