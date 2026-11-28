//
//  BulkEditorView.swift
//  Clasp
//

import AppKit
import ClaspDevice
import SwiftUI

/// 우측 여러 키 일괄 지정 패널(설계 8.2 v0.25, D8). 키 하나와 같은 두 탭(동작 / LED).
/// 동작 탭에는 대상 앱만, LED 탭에는 LED 색과 효과(D14)를 넣는다(앱 열기 P7h 안 넣음). 키 이름(D9)·동작은 키마다 따로. "선택한 키에 적용".
struct BulkEditorView: View {
    @Bindable var model: SettingsModel
    @State private var pickerOpen = false
    @State private var pickerProblem: String?

    private var keyList: String {
        "키 " + model.selectedKeys.sorted().map(String.init).joined(separator: ", ")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(model.selectedKeys.count)개 키 선택됨").font(.title2.bold())
                    Text(keyList).font(.callout).foregroundStyle(.secondary)
                }
                tabPicker
                switch model.selectedTab {
                case .action: actionTab
                case .led: ledTab
                }
                notes
                rules
            }
            .padding(16)
        }
    }

    // MARK: 탭

    private var tabPicker: some View {
        HStack(spacing: 2) {
            tabSegment(title: "동작", tab: .action)
            tabSegment(title: "LED", tab: .led)
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.12)))
    }

    private func tabSegment(title: String, tab: SettingsModel.KeyDetailTab) -> some View {
        let selected = model.selectedTab == tab
        return Button { model.selectTab(tab) } label: {
            Text(title)
                .font(.callout.weight(selected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(selected ? Color(nsColor: .controlBackgroundColor) : Color.clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 동작 탭 — 대상 앱만 (동작은 키마다 따로)

    @ViewBuilder private var actionTab: some View {
        section("대상 앱") { appButton }
        applyButton
    }

    // MARK: LED 탭 — LED 색과 효과 (D14)

    @ViewBuilder private var ledTab: some View {
        colorSection
        effectSection
        applyButton
    }

    private var applyButton: some View {
        HStack {
            Spacer()
            Button("선택한 키에 적용") { model.applyBulk() }
                .disabled(!model.canApplyBulk)
        }
        .padding(.top, 4)
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.bold())
            content()
        }
    }

    // MARK: 대상 앱

    private var appButton: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                model.catalog.refresh()
                pickerOpen = true
            } label: {
                HStack {
                    if let app = model.bulkApp {
                        AppIconView(bundleId: app.bundleId, pathHint: nil)
                        Text(app.name)
                    } else {
                        switch model.bulkAppValue {
                        case .same(let app):
                            AppIconView(bundleId: app.bundleId, pathHint: nil)
                            Text(app.name)
                        case .mixed: Text("여러 값").foregroundStyle(.secondary)
                        case .unset: Text("앱 선택…").foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.caption)
                }
                .frame(maxWidth: .infinity)
            }
            .alert("대상 앱을 바꿀까요?", isPresented: Binding(get: { model.pendingBulk != nil }, set: { if !$0 { model.cancelPendingBulk() } })) {
                Button("취소", role: .cancel) { model.cancelPendingBulk() }
                Button("바꾸기", role: .destructive) { model.confirmPendingBulk() }
            } message: {
                Text(Self.confirmMessage(selected: model.selectedKeys.count, plan: model.pendingBulk, appName: model.bulkApp?.name ?? ""))
            }
            .popover(isPresented: $pickerOpen, arrowEdge: .bottom) {
                AppPickerView(catalog: model.catalog) { entry in
                    model.bulkApp = entry.ref
                    pickerOpen = false
                } chooseOther: {
                    let result = model.catalog.chooseOther()
                    if let entry = result.entry {
                        model.bulkApp = entry.ref
                        pickerOpen = false
                    }
                    pickerProblem = result.problem
                }
            }
            if let pickerProblem { Text(pickerProblem).font(.caption).foregroundStyle(.red) }
        }
    }

    /// 화면 설계 4절 Q2 문구. 앞 문장은 동작이 있는 선택 키 수, 뒤 문장은 실제로 지워질 키 수(같은 앱인 키는 안 지워지므로 다를 수 있다).
    static func confirmMessage(selected: Int, plan: BulkPlan?, appName: String) -> String {
        let cleared = plan?.clearKeys.count ?? 0
        let withAction = plan?.keysWithAction ?? 0
        return "선택한 \(selected)개 키 중 \(withAction)개에 동작이 지정되어 있습니다.\n"
            + "대상 앱을 \(appName)(으)로 바꾸면 이 \(cleared)개 키의 동작이 지워집니다.\n"
            + "(지운 키는 동작 미지정 상태가 되고 LED가 꺼집니다)"
    }

    // MARK: LED 색

    private var shownHex: String? {
        if let t = model.bulkColorText { return HexColor.parse(t)?.hex }
        if case .same(let hex) = model.bulkColorValue { return hex }
        return nil
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("LED 색 (켜짐)").font(.subheadline.bold())
            Text("라벨이 잘 보이는 색").font(.caption).foregroundStyle(.secondary)
            swatches(LEDPalette.readable)
            Text("그 외 (라벨 글씨 대비 낮음)").font(.caption).foregroundStyle(.secondary)
            swatches(LEDPalette.others)
            HStack {
                Text("#")
                TextField(model.bulkColorValue == .mixed ? "여러 값" : "RRGGBB",
                          text: Binding(get: { model.bulkColorText ?? (shownHex ?? "") }, set: { model.bulkColorText = $0 }))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 100)
                    .font(.system(.body, design: .monospaced))
                if let hex = shownHex, let rgb = RGB(hex: hex) {
                    RoundedRectangle(cornerRadius: 4).fill(Color(rgb)).frame(width: 24, height: 24)
                } else if model.bulkColorInvalid {
                    Text("6자리 HEX").font(.caption).foregroundStyle(.red)
                }
                Spacer()
                Button("장치에서 미리보기") { model.previewBulk() }
                    .disabled(!model.previewAvailability.isReady || model.bulkPreviewColor == nil)
                    .help(model.previewAvailability.message ?? "고른 색과 효과를 선택한 키 중 가장 작은 번호 하나의 LED에 잠깐 켭니다(저장하지 않음)")
            }
            if let message = model.previewAvailability.message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            } else if let key = model.bulkPreviewKey {
                Text(model.previewKeyId == key ? "키 \(key)에서 미리보기 중 — 곧 원래 상태로 돌아갑니다"
                                               : "미리보기는 선택한 키 중 가장 작은 번호(키 \(key)) 하나에만 켜집니다")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func swatches(_ colors: [PaletteColor]) -> some View {
        HStack(spacing: 6) {
            ForEach(colors) { c in
                Button { model.bulkColorText = c.hex } label: {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(RGB(hex: c.hex) ?? .off))
                        .frame(width: 30, height: 30)
                        .overlay(RoundedRectangle(cornerRadius: 6)
                            .stroke(shownHex == c.hex ? Color.accentColor : Color.secondary.opacity(0.4),
                                    lineWidth: shownHex == c.hex ? 3 : 1))
                }
                .buttonStyle(.plain)
                .help("\(c.name) \(c.hex)")
            }
        }
    }

    // MARK: LED 효과 (D14, 세부 설정은 키 하나 편집과 같음)

    private var effectSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("LED 효과").font(.subheadline.bold())
            if model.bulkEffectValue == .mixed {
                Text("여러 값").font(.caption).foregroundStyle(.secondary)
            }
            Picker("종류", selection: $model.bulkEffect.kind) {
                ForEach(LEDEffectKind.allCases, id: \.self) { kind in
                    Text(kind.label).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            switch model.bulkEffect.kind {
            case .steady:
                EmptyView()
            case .blink:
                speedPicker($model.bulkEffect.blinkSpeed, paired: true)
                if model.bulkEffect.blinkSpeed == .custom {
                    HStack(spacing: 12) {
                        msField("켜짐", binding: $model.bulkEffect.blinkOnMs)
                        msField("꺼짐", binding: $model.bulkEffect.blinkOffMs)
                    }
                }
            case .pressFlash:
                Picker("모양", selection: $model.bulkEffect.flashShape) {
                    ForEach(Self.shapeOptions, id: \.self) { shape in
                        Text(shape.label).tag(shape)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Picker("누를 때", selection: $model.bulkEffect.flashTrigger) {
                    ForEach(Self.triggerOptions, id: \.self) { trigger in
                        Text(trigger.label).tag(trigger)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                // fadeIn·fadeOut은 속도 설정을 노출하지 않는다(D14, 속도 비트 값 미확정)
                if model.bulkEffect.flashShape.usesOnTime {
                    speedPicker($model.bulkEffect.flashSpeed, paired: false)
                    if model.bulkEffect.flashSpeed == .custom {
                        HStack(spacing: 12) {
                            msField("켜짐", binding: $model.bulkEffect.flashOnMs)
                        }
                    }
                }
            }
            if let problem = model.bulkEffect.problem {
                Text(problem).font(.caption).foregroundStyle(.red)
            }
        }
    }

    private static let speedOptions: [LEDEffectSpeed] = [.fast, .normal, .slow, .custom]
    private static let shapeOptions: [LEDEffectShape] = [.blinkOnce, .breathingOnce, .fadeIn, .fadeOut]
    private static let triggerOptions: [LEDEffectTrigger] = [.pressLightUp, .pressFadeIn]

    /// 속도 프리셋(키 하나 편집과 같은 문구). blink은 켜짐·꺼짐이 함께라 시간이 쌍으로 표기된다.
    private static func speedLabel(_ speed: LEDEffectSpeed, paired: Bool) -> String {
        switch speed {
        case .fast: paired ? "빠르게 약 0.2/0.2초" : "빠르게 약 0.2초"
        case .normal: paired ? "보통 약 0.4/0.4초(기본)" : "보통 약 0.4초(기본)"
        case .slow: paired ? "느리게 약 0.8/0.8초" : "느리게 약 0.8초"
        case .custom: "직접 입력"
        }
    }

    private func speedPicker(_ selection: Binding<LEDEffectSpeed>, paired: Bool) -> some View {
        Picker("속도", selection: selection) {
            ForEach(Self.speedOptions, id: \.self) { speed in
                Text(Self.speedLabel(speed, paired: paired)).tag(speed)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private func msField(_ title: String, binding: Binding<String>) -> some View {
        HStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            TextField("0", text: binding)
                .textFieldStyle(.roundedBorder)
                .frame(width: 70)
                .font(.system(.body, design: .monospaced))
        }
    }

    // MARK: 안내

    @ViewBuilder private var notes: some View {
        if let plan = model.bulkPlan, !plan.skippedKeys.isEmpty {
            Text("바인딩이 없는 키 \(plan.skippedKeys.count)개는 대상 앱을 정하지 않으면 색이 적용되지 않습니다 (키 \(plan.skippedKeys.map(String.init).joined(separator: ", ")))")
                .font(.caption).foregroundStyle(.orange)
        }
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("일괄 지정 규칙 (D8)").font(.caption.bold())
            Text("• 동작 탭: 대상 앱 · LED 탭: 색과 효과")
            Text("• 동작과 키 이름은 키마다 따로 지정합니다")
            Text("• 선택한 키의 값이 서로 다르면 \"여러 값\"으로 표시")
            Text("• 적용 후 \"저장\"을 눌러야 반영됩니다 (Q4)")
        }
        .font(.caption).foregroundStyle(.secondary)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
    }
}

/// 화면 라벨(키 하나 편집과 같은 문구, D14)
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
