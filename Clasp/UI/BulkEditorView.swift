//
//  BulkEditorView.swift
//  Clasp
//

import AppKit
import ClaspDevice
import SwiftUI

/// 우측 키 상세, 여러 키 선택(설계 8.2, D8): 키 하나와 같은 두 탭. 동작 탭에는 대상 앱만, LED 탭에는 LED 색과 효과.
/// 키 이름(D9)·동작은 넣지 않는다. "선택한 키에 적용"은 두 탭의 입력을 함께 적용하므로 탭 밖(공통)에 둔다.
struct BulkEditorView: View {
    @Bindable var model: SettingsModel
    @State private var pickerOpen = false
    @State private var pickerProblem: String?

    private var keyList: String {
        "키 " + model.selectedKeys.sorted().map(String.init).joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(model.selectedKeys.count)개 키 선택됨").font(.title2.bold())
                Text(keyList).font(.callout).foregroundStyle(.secondary)
            }
            .padding(16)
            KeyDetailTabBar(model: model)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch model.selectedTab {
                    case .action:
                        section("대상 앱") { appButton }
                        Text("동작은 키를 하나씩 선택해 지정합니다").font(.caption).foregroundStyle(.secondary)
                    case .led:
                        section("LED 색 (켜짐)") { colorSection }
                        effectSection
                    }
                    rules
                }
                .padding(16)
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                notes.frame(height: 16, alignment: .leading)
                HStack {
                    Spacer()
                    Button("선택한 키에 적용") { model.applyBulk() }
                        .disabled(!model.canApplyBulk)
                }
                Text("적용 후 \"저장\"을 눌러야 반영됩니다 (Q4)").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
        }
        .alert("대상 앱을 바꿀까요?", isPresented: Binding(get: { model.pendingBulk != nil }, set: { if !$0 { model.cancelPendingBulk() } })) {
            Button("취소", role: .cancel) { model.cancelPendingBulk() }
            Button("바꾸기", role: .destructive) { model.confirmPendingBulk() }
        } message: {
            Text(Self.confirmMessage(selected: model.selectedKeys.count, plan: model.pendingBulk, appName: model.bulkApp?.name ?? ""))
        }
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
                    .disabled(!model.previewAvailability.isReady || model.bulkPreviewColor == nil
                              || (!model.bulkPreviewOpensApp && model.bulkEffectEdit?.problem != nil))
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

    private var effectSection: some View {
        LEDEffectEditorView(
            value: Binding(
                get: {
                    if let edit = model.bulkEffectEdit { return edit }
                    if case .same(let effect) = model.bulkEffectValue { return LEDEffectEdit(effect: effect) }
                    if case .unset = model.bulkEffectValue { return LEDEffectEdit() }
                    return nil
                },
                set: { model.bulkEffectEdit = $0 }
            ),
            showsMixedValue: model.bulkEffectValue == .mixed
        )
    }

    // MARK: 안내

    @ViewBuilder private var notes: some View {
        let keys = model.bulkInput.isEmpty ? model.bulkSkippedKeys : model.bulkPlan?.skippedKeys ?? []
        if keys.isEmpty {
            Color.clear.accessibilityHidden(true)
        } else {
            Text("대상 앱이 없는 키 \(keys.count)개에는 색과 효과가 적용되지 않습니다")
                .font(.caption).foregroundStyle(.orange)
                .help("키 \(keys.map(String.init).joined(separator: ", "))")
        }
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("일괄 지정 규칙 (D8)").font(.caption.bold())
            Text("• 동작 탭: 대상 앱 · LED 탭: 색과 효과")
            Text("• 앱 열기 키에는 색만 적용하고 기존 효과는 보존합니다")
            Text("• 동작은 키를 하나씩 선택해 지정합니다")
            Text("• 선택한 키의 값이 서로 다르면 \"여러 값\"으로 표시")
            Text("• 키 이름은 키마다 따로 입력합니다")
        }
        .font(.caption).foregroundStyle(.secondary)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.08)))
    }
}
