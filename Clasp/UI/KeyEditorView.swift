//
//  KeyEditorView.swift
//  Clasp
//

import AppKit
import ClaspDevice
import SwiftUI

/// 우측 키 하나 편집(설계 8.2 v0.25): 머리(키 번호·행·열·대상 앱 실행 여부·LED 상태·키 이름 D9, 탭 밖)
/// + 탭 두 개(동작 / LED) + 공통(바인딩 삭제; 하단 저장 영역은 설정 창 하단). 탭을 바꿔도 편집본 유지.
struct KeyEditorView: View {
    @Bindable var model: SettingsModel
    @State private var pickerOpen = false
    @State private var pickerProblem: String?

    var body: some View {
        if let edit = model.edit {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header(edit)
                    tabPicker(edit)
                    switch model.selectedTab {
                    case .action: actionTab(edit)
                    case .led: ledTab(edit)
                    }
                    Divider()
                    // 공통(탭 밖)
                    Button("바인딩 삭제", role: .destructive) { model.deleteBinding() }
                        .disabled(model.draft?.work.binding(forKeyID: edit.keyId) == nil)
                }
                .padding(16)
            }
        }
    }

    // MARK: 머리(탭 밖)

    private func header(_ edit: KeyEdit) -> some View {
        let pos = KeyLayout.position(ofKeyID: edit.keyId)
        let info = model.cell(edit.keyId)
        return VStack(alignment: .leading, spacing: 4) {
            Text("키 \(edit.keyId)").font(.title2.bold())
            Text("행 \(pos?.row ?? 0) · 열 \(pos?.column ?? 0)" + statusText(info))
                .font(.callout).foregroundStyle(.secondary)
            // 키 이름(D9; 키에 붙으므로 탭 밖).
            VStack(alignment: .leading, spacing: 4) {
                Text("키 이름").font(.subheadline.bold())
                TextField("키 라벨에 적을 이름", text: field(\.name, ""))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("키 이름")
            }
            .padding(.top, 4)
        }
    }

    /// 대상 앱 실행 여부와 LED 상태(8.2 머리).
    private func statusText(_ info: CellInfo?) -> String {
        guard let info, info.kind != .empty else { return "" }
        if !info.appInstalled { return " · 대상 앱 미설치" }
        return info.appRunning ? (info.ledOn ? " · 대상 앱 실행 중 · LED 켜짐" : " · 대상 앱 실행 중 · 동작 미지정이라 LED 꺼짐")
                               : " · 대상 앱 실행 안 됨 · LED 꺼짐"
    }

    // MARK: 탭

    /// 탭 두 개(동작 / LED). 마지막으로 연 탭은 다른 키를 선택해도 유지(8.2).
    /// 동작이 지정되지 않은 키는 동작 탭 이름 옆 주황 점(Q1).
    private func tabPicker(_ edit: KeyEdit) -> some View {
        HStack(spacing: 2) {
            tabSegment(title: "동작", tab: .action, dot: edit.action.action == nil)
            tabSegment(title: "LED", tab: .led, dot: false)
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.12)))
    }

    private func tabSegment(title: String, tab: SettingsModel.KeyDetailTab, dot: Bool) -> some View {
        let selected = model.selectedTab == tab
        return Button { model.selectTab(tab) } label: {
            HStack(spacing: 5) {
                Text(title)
                if dot { Circle().fill(Color.orange).frame(width: 6, height: 6) }
            }
            .font(.callout.weight(selected ? .semibold : .regular))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Color(nsColor: .controlBackgroundColor) : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 동작 탭 (기본)

    @ViewBuilder private func actionTab(_ edit: KeyEdit) -> some View {
        section("대상 앱") { appButton(edit) }
        section("동작 종류") {
            Picker("동작 종류", selection: kindBinding) {
                ForEach(ActionKind.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            ActionEditorView(model: model, edit: edit)
        }
        .disabled(edit.app == nil)
        HStack {
            Spacer()
            Button("실행해 보기") { model.runTrial() }
                .disabled(!model.trialAvailability.isReady || model.trialStatus == .running)
                .help(model.trialAvailability.message ?? "대상 앱을 앞으로 가져와 이 동작을 한 번 실행합니다(저장하지 않은 내용으로)")
        }
        trialNote
    }

    @ViewBuilder private var trialNote: some View {
        switch model.trialStatus {
        case .running: Text("대상 앱을 앞으로 가져와 실행하는 중…").font(.caption).foregroundStyle(.secondary)
        case .done(let outcome):
            Text("실행해 보기: \(outcome.message)").font(.caption).foregroundStyle(outcome.isSuccess ? Color.green : Color.red)
        case nil:
            if let message = model.trialAvailability.message, model.edit?.app != nil {
                Text(message).font(.caption).foregroundStyle(.secondary)
            } else {
                Text("실행해 보면 대상 앱이 앞으로 나옵니다(Clasp 창은 돌아오지 않음). 결과는 여기에 표시됩니다").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: LED 탭 (색 + 효과, D14)

    @ViewBuilder private func ledTab(_ edit: KeyEdit) -> some View {
        colorSection(edit)
            .disabled(edit.app == nil)
        effectSection(edit)
            .disabled(edit.app == nil)
    }

    /// LED 효과 섹션(화면 3-1절). 고른 효과의 세부 설정을 보여 준다.
    private func effectSection(_ edit: KeyEdit) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("LED 효과").font(.subheadline.bold())
            Text("앱 실행 중일 때의 모양").font(.caption).foregroundStyle(.secondary)
            Picker("LED 효과", selection: effectKindBinding) {
                ForEach(LEDEffectKind.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            switch edit.effect.kind {
            case .steady:
                Text("세부 설정 없음 · 눌러도 변화 없음").font(.caption).foregroundStyle(.secondary)
            case .blink:
                speedPicker("속도", selection: field(\.effect.blinkSpeed, .normal), paired: true)
                if edit.effect.blinkSpeed == .custom {
                    msField("켜짐 시간 (ms)", \.effect.blinkOnMs)
                    msField("꺼짐 시간 (ms)", \.effect.blinkOffMs)
                }
            case .pressFlash:
                Picker("모양", selection: field(\.effect.flashShape, .blinkOnce)) {
                    ForEach([LEDEffectShape.blinkOnce, .breathingOnce, .fadeIn, .fadeOut], id: \.self) {
                        Text($0.label).tag($0)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Picker("누를 때", selection: field(\.effect.flashTrigger, .pressLightUp)) {
                    ForEach([LEDEffectTrigger.pressLightUp, .pressFadeIn], id: \.self) {
                        Text($0.label).tag($0)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                // fadeIn·fadeOut은 속도 비트 값이 미확정이라 속도 설정을 노출하지 않는다(D14)
                if edit.effect.flashShape.usesOnTime {
                    speedPicker("속도", selection: field(\.effect.flashSpeed, .normal), paired: false)
                    if edit.effect.flashSpeed == .custom {
                        msField("켜짐 시간 (ms)", \.effect.flashOnMs)
                    }
                }
            }
            if let problem = edit.effect.problem {
                Text(problem).font(.caption).foregroundStyle(.red)
            }
        }
    }

    /// 속도 4칸(빠르게/보통/느리게/직접 입력). `paired`가 true면 켜짐·꺼짐 시간을 함께 표시한다.
    private func speedPicker(_ title: String, selection: Binding<LEDEffectSpeed>, paired: Bool) -> some View {
        Picker(title, selection: selection) {
            ForEach([LEDEffectSpeed.fast, .normal, .slow, .custom], id: \.self) {
                Text(speedLabel($0, paired: paired)).tag($0)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    /// 프리셋 라벨의 약 시간(8ms 단위: 25=약 0.2초, 50=약 0.4초, 100=약 0.8초).
    private func speedLabel(_ speed: LEDEffectSpeed, paired: Bool) -> String {
        switch speed {
        case .fast: paired ? "빠르게 약 0.2/0.2초" : "빠르게 약 0.2초"
        case .normal: paired ? "보통 약 0.4/0.4초(기본)" : "보통 약 0.4초(기본)"
        case .slow: paired ? "느리게 약 0.8/0.8초" : "느리게 약 0.8초"
        case .custom: "직접 입력"
        }
    }

    private func msField(_ label: String, _ kp: WritableKeyPath<KeyEdit, String>) -> some View {
        HStack {
            Text(label)
            TextField("ms", text: field(kp, ""))
                .textFieldStyle(.roundedBorder)
                .frame(width: 80)
                .font(.system(.body, design: .monospaced))
            Spacer()
        }
    }

    // MARK: 바인딩 도우미

    private func field<T>(_ kp: WritableKeyPath<KeyEdit, T>, _ fallback: T) -> Binding<T> {
        Binding(get: { model.edit?[keyPath: kp] ?? fallback }, set: { model.edit?[keyPath: kp] = $0 })
    }

    private var kindBinding: Binding<ActionKind> {
        Binding(get: { model.edit?.action.kind ?? .none }, set: { model.edit?.action.kind = $0 })
    }

    private var effectKindBinding: Binding<LEDEffectKind> {
        Binding(get: { model.edit?.effect.kind ?? .steady }, set: { model.edit?.effect.kind = $0 })
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.bold())
            content()
        }
    }

    // MARK: 대상 앱

    private func appButton(_ edit: KeyEdit) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                model.catalog.refresh()
                pickerOpen = true
            } label: {
                HStack {
                    if let app = edit.app {
                        AppIconView(bundleId: app.bundleId, pathHint: nil)
                        Text(app.name)
                    } else {
                        Text("앱 선택…").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.caption)
                }
                .frame(maxWidth: .infinity)
            }
            .alert("대상 앱을 바꾸면 이 키의 동작이 지워집니다", isPresented: Binding(get: { model.pendingApp != nil }, set: { if !$0 { model.cancelPendingApp() } })) {
                Button("동작 지우고 변경", role: .destructive) { model.confirmPendingApp() }
                Button("취소", role: .cancel) { model.cancelPendingApp() }
            } message: {
                Text("\(model.pendingApp?.name ?? "")(으)로 바꾸면 동작이 미지정이 되고 LED가 꺼집니다. 저장하기 전에는 바뀌지 않습니다.")
            }
            .popover(isPresented: $pickerOpen, arrowEdge: .bottom) {
                AppPickerView(catalog: model.catalog) { entry in
                    model.requestApp(entry)
                    pickerOpen = false
                } chooseOther: {
                    let result = model.catalog.chooseOther()
                    if let entry = result.entry {
                        model.requestApp(entry)
                        pickerOpen = false
                    }
                    pickerProblem = result.problem
                }
            }
            if let pickerProblem { Text(pickerProblem).font(.caption).foregroundStyle(.red) }
            if edit.app == nil {
                Text("앱을 고르면 이 키의 바인딩이 만들어집니다").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: LED 색

    private func colorSection(_ edit: KeyEdit) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("LED 색 (켜짐)").font(.subheadline.bold())
            Text("라벨이 잘 보이는 색").font(.caption).foregroundStyle(.secondary)
            swatches(LEDPalette.readable, selected: edit.colorValue?.hex)
            Text("그 외 (라벨 글씨 대비 낮음)").font(.caption).foregroundStyle(.secondary)
            swatches(LEDPalette.others, selected: edit.colorValue?.hex)
            HStack {
                Text("#")
                TextField("RRGGBB", text: Binding(get: { model.edit?.colorText ?? "" }, set: { model.setColor(hex: $0) }))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 100)
                    .font(.system(.body, design: .monospaced))
                if let rgb = edit.colorValue {
                    RoundedRectangle(cornerRadius: 4).fill(Color(rgb)).frame(width: 24, height: 24)
                } else if edit.app != nil {
                    Text("6자리 HEX").font(.caption).foregroundStyle(.red)
                }
                Spacer()
                Button("장치에서 미리보기") { model.previewSingle() }
                    .disabled(!model.previewAvailability.isReady || edit.colorValue == nil)
                    .help(model.previewAvailability.message ?? "고른 색과 효과를 이 키 LED에 잠깐 켭니다(저장하지 않음)")
            }
            if let message = model.previewAvailability.message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            } else if model.previewKeyId == edit.keyId {
                Text("미리보기 중 — 곧 원래 상태로 돌아갑니다").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func swatches(_ colors: [PaletteColor], selected: String?) -> some View {
        HStack(spacing: 6) {
            ForEach(colors) { c in
                Button { model.setColor(hex: c.hex) } label: {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(RGB(hex: c.hex) ?? .off))
                        .frame(width: 30, height: 30)
                        .overlay(RoundedRectangle(cornerRadius: 6)
                            .stroke(selected == c.hex ? Color.accentColor : Color.secondary.opacity(0.4),
                                    lineWidth: selected == c.hex ? 3 : 1))
                }
                .buttonStyle(.plain)
                .help("\(c.name) \(c.hex)")
            }
        }
    }
}

/// LED 효과 세부 라벨(D14 표). ClaspDevice enum에 표시 이름이 없어 화면에서 쓴다.
private extension LEDEffectShape {
    var label: String {
        switch self {
        case .blinkOnce: "한 번 깜박"
        case .breathingOnce: "한 번 숨쉬기"
        case .fadeIn: "서서히 켜짐"
        case .fadeOut: "서서히 꺼짐"
        }
    }
}

private extension LEDEffectTrigger {
    var label: String {
        switch self {
        case .pressLightUp: "바로"
        case .pressFadeIn: "서서히"
        }
    }
}

struct AppIconView: View {
    let bundleId: String
    let pathHint: String?

    var body: some View {
        let path = pathHint ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId)?.path
        Image(nsImage: path.map { NSWorkspace.shared.icon(forFile: $0) } ?? NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil)!)
            .resizable().frame(width: 20, height: 20)
    }
}

/// 대상 앱 목록(8.3): 실행 중인 앱 → 설치된 앱 → "다른 앱 선택…".
struct AppPickerView: View {
    let catalog: AppCatalog
    let choose: (AppEntry) -> Void
    let chooseOther: () -> Void
    @State private var search = ""

    private func filtered(_ list: [AppEntry]) -> [AppEntry] {
        search.isEmpty ? list : list.filter { $0.name.localizedCaseInsensitiveContains(search) || $0.bundleId.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("앱 검색", text: $search).textFieldStyle(.roundedBorder).padding(8)
            List {
                let running = filtered(catalog.running)
                if !running.isEmpty {
                    Section("실행 중인 앱") { ForEach(running) { row($0) } }
                }
                let runningIds = Set(catalog.running.map(\.bundleId))
                let installed = filtered(catalog.installed).filter { !runningIds.contains($0.bundleId) }
                Section(catalog.loading && installed.isEmpty ? "설치된 앱 (불러오는 중…)" : "설치된 앱") {
                    ForEach(installed) { row($0) }
                }
            }
            .listStyle(.plain)
            Divider()
            Button("다른 앱 선택…") { chooseOther() }.padding(8)
        }
        .frame(width: 320, height: 420)
    }

    private func row(_ entry: AppEntry) -> some View {
        Button { choose(entry) } label: {
            HStack {
                AppIconView(bundleId: entry.bundleId, pathHint: entry.path)
                Text(entry.name).lineLimit(1)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
