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

/// 설정 창 — 왼쪽 사이드바 + 오른쪽 내용 영역(설계 8.2 v0.25, 화면 설계 2~6-1절).
/// 사이드바 항목: 키 배치(기본) / 장치 / 앱 플러그인 / 일반. 사이드바 아래에 선택한 장치 상태.
/// 키 배치 화면: 제목 + 장치 표시 / 6×4 격자 / 우측 키 상세(동작·LED 탭) / 하단 저장 영역(Q4).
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

    /// 사이드바 폭.
    static let sidebarWidth: CGFloat = 190
    /// 창 최소 폭 계산용 최소 내용 폭. **이 상수 한 곳에서만 정한다**(창 잘림·사이드바 밀림 방지).
    /// 기존 960. 키 배치 화면(격자 600 + 구분선 1 + 키 상세 380 = 981)이 이보다 넓으면 내용 영역이 스크롤되되 사이드바는 잘리지 않는다.
    static let contentMinWidth: CGFloat = 960

    init(keypad: KeypadInputModel, accessibility: AccessibilityPermission) {
        self.keypad = keypad
        self.accessibility = accessibility
        let settings = SettingsModel(coordinator: keypad.coordinator)
        _model = State(initialValue: settings)
        _chooser = State(initialValue: DeviceChooserModel(keypad: keypad, settings: settings))
    }

    var body: some View {
        HStack(spacing: 0) {
            // 사이드바는 항상 표시: 고정 폭 + 우선순위로 내용이 창을 줄여도 밀려나거나 잘리지 않게 한다.
            sidebar
                .frame(width: Self.sidebarWidth, alignment: .topLeading)
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
            Divider()
            // 내용 영역: 최소 폭 0으로 남는 공간을 채우고 넘치면 스크롤. 사이드바를 밀어내지 않는다.
            VStack(spacing: 0) {
                // 권한 없음 배너는 내용 영역 상단(8.2)
                if !accessibility.isTrusted { permissionBanner }
                content
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
        }
        // 창 최소 폭 = 사이드바 + 구분선(1) + 최소 내용. 최소 폭 값은 `contentMinWidth` 한 곳. (N1 `.windowResizability(.contentSize)` 유지.)
        .frame(minWidth: Self.sidebarWidth + 1 + Self.contentMinWidth,
               idealWidth: Self.sidebarWidth + 1 + Self.contentMinWidth)
        .background(SettingsWindowTracker(model: model, onShown: {
            accessibility.refresh()
            keypad.recheckPermissions(trigger: "설정 창 표시")
        }))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            accessibility.refresh()  // 폴링하지 않고 앱이 활성화될 때(시스템 설정에서 돌아올 때)만 다시 확인
        }
    }

    // MARK: 사이드바

    private var sidebar: some View {
        let input = keypad.menuBarInput
        return VStack(alignment: .leading, spacing: 2) {
            sidebarItem(.keyLayout, title: "키 배치", symbol: "square.grid.3x2")
            sidebarItem(.device, title: "장치", symbol: "keyboard")
            sidebarItem(.appPlugins, title: "앱 플러그인", symbol: "puzzlepiece.extension")
            sidebarItem(.general, title: "일반", symbol: "gearshape")
            Spacer(minLength: 12)
            Divider().padding(.trailing, 8)
            // 사이드바 아래: 선택한 장치 이름·연결 상태·입력 차단 상태. 메뉴바(8.1)와 같은 원천.
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle().fill(input.deviceReady ? Color.green : Color.gray).frame(width: 7, height: 7)
                    Text(MenuBarStatus.deviceLine(input)).font(.caption.weight(.medium)).lineLimit(1)
                }
                Text(MenuBarStatus.blockingLine(input)).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                if let sub = MenuBarStatus.deviceSubline(input) {
                    Text(sub).font(.caption2).foregroundStyle(.secondary)
                }
                // 손쉬운 사용 권한이 없으면 경고 + 시스템 설정 열기(8.1·8.2, 메뉴바와 같은 원천)
                if !input.accessibilityTrusted {
                    Label("손쉬운 사용 권한 필요", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption2).foregroundStyle(.orange).lineLimit(2)
                    Text("동작 실행·입력 차단이 안 됩니다").font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                    Button("시스템 설정 열기") { AccessibilityPermission.openSystemSettings() }
                        .buttonStyle(.link).font(.caption2)
                }
            }
            .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 12)
        }
        .padding(.top, 12)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.5))
    }

    private func sidebarItem(_ screen: SettingsModel.SettingsScreen, title: String, symbol: String) -> some View {
        let selected = model.effectiveScreen == screen
        return Button { model.selectScreen(screen) } label: {
            Label(title, systemImage: symbol)
                .font(.body.weight(selected ? .semibold : .regular))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(selected ? Color.accentColor.opacity(0.16) : Color.clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
    }

    // MARK: 내용 영역

    @ViewBuilder private var content: some View {
        switch model.effectiveScreen {
        case .keyLayout: editorBody
        case .device: DeviceChooserView(model: chooser)
        case .appPlugins: appPluginsPlaceholder
        case .general: GeneralSettingsView(coordinator: keypad.coordinator, settings: model)
        }
    }

    /// 앱 플러그인 화면은 아직 없다(L4). 사이드바 항목은 두고 빈 화면을 둔다(8.5; P7s).
    private var appPluginsPlaceholder: some View {
        VStack(spacing: 8) {
            Image(systemName: "puzzlepiece.extension").font(.largeTitle).foregroundStyle(.secondary)
            Text("앱 플러그인").font(.title3.bold())
            Text("L4에서 추가").font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 키 배치 화면(상단 / 격자 / 편집 / 하단)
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

    /// 키 배치 화면 상단: 제목 + 장치 표시(드롭다운, 장치 전환 → 장치 화면 D11).
    private var topBar: some View {
        HStack(spacing: 12) {
            Text("키 배치").font(.title3.bold())
            // 장치 표시를 누르면 장치 선택 화면(D11, 8.4: 사이드바 "장치"와 같은 화면)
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
            .help("장치 선택 화면 열기")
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
