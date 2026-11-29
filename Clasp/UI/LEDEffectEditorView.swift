//
//  LEDEffectEditorView.swift
//  Clasp
//

import ClaspDevice
import SwiftUI

/// 단일·일괄 LED 탭 공용. 효과나 속도를 바꿔도 세부 설정 영역의 높이가 일정하다.
struct LEDEffectEditorView: View {
    @Binding var value: LEDEffectEdit?
    var showsMixedValue = false

    private var edit: LEDEffectEdit { value ?? LEDEffectEdit() }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("LED 효과").font(.subheadline.bold())
                if showsMixedValue && value == nil {
                    Text("여러 값").font(.caption).foregroundStyle(.secondary)
                }
            }

            Picker("LED 효과", selection: Binding(
                get: { value?.kind },
                set: { if let kind = $0 { value = editWithKind(kind) } }
            )) {
                ForEach(LEDEffectKind.allCases, id: \.self) { kind in
                    Text(kind.label).tag(Optional(kind))
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            VStack(alignment: .leading, spacing: 6) {
                switch value?.kind {
                case .blink:
                    speedRow(field(\.blinkSpeed))
                    if edit.blinkSpeed == .custom {
                        durationRow("켜짐", field(\.blinkOnMs))
                        durationRow("꺼짐", field(\.blinkOffMs))
                    }
                case .pressFlash:
                    row("반응 모양") {
                        Picker("반응 모양", selection: field(\.flashShape)) {
                            Text("한 번 깜박").tag(LEDEffectShape.blinkOnce)
                            Text("한 번 숨쉬기").tag(LEDEffectShape.breathingOnce)
                            Text("서서히 켜짐").tag(LEDEffectShape.fadeIn)
                            Text("서서히 꺼짐").tag(LEDEffectShape.fadeOut)
                        }
                        .labelsHidden()
                    }
                    row("누를 때") {
                        Picker("누를 때", selection: field(\.flashTrigger)) {
                            Text("바로").tag(LEDEffectTrigger.pressLightUp)
                            Text("서서히").tag(LEDEffectTrigger.pressFadeIn)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                    if edit.flashShape.usesOnTime {
                        speedRow(field(\.flashSpeed))
                        if edit.flashSpeed == .custom {
                            durationRow("켜짐", field(\.flashOnMs))
                        }
                    }
                case .steady, nil:
                    EmptyView()
                }
                if let problem = value?.problem {
                    Text(problem).font(.caption).foregroundStyle(.red)
                } else if let speedHelp {
                    Text(speedHelp).font(.caption).foregroundStyle(.secondary)
                }
                if value?.kind == .pressFlash {
                    Text(pressFlashHelp)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: 200, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var pressFlashHelp: String {
        guard edit.flashShape == .blinkOnce else {
            return "누르면 고른 모양으로 반응합니다. 반응 전후 상태는 ‘한 번 깜박’에서 확인했습니다."
        }
        switch edit.flashTrigger {
        case .pressLightUp:
            return "처음 켜짐 → 누르면 한 번 깜박이고 꺼짐. 꺼진 상태에서 누르면 켜졌다가 서서히 꺼짐."
        case .pressFadeIn:
            return "처음 꺼짐 → 누르면 서서히 켜짐. 켜진 상태에서 누르면 꺼졌다가 서서히 켜짐."
        }
    }

    private var speedHelp: String? {
        let speed: LEDEffectSpeed
        switch value?.kind {
        case .blink: speed = edit.blinkSpeed
        case .pressFlash where edit.flashShape.usesOnTime: speed = edit.flashSpeed
        default: return nil
        }
        guard let ticks = speed.presetTicks else { return "8ms 단위로 반올림 (8~2040ms)" }
        let ms = ticks * 8
        return edit.kind == .blink ? "켜짐 약 \(ms)ms · 꺼짐 약 \(ms)ms" : "켜짐 설정 약 \(ms)ms"
    }

    private func editWithKind(_ kind: LEDEffectKind) -> LEDEffectEdit {
        var next = edit
        next.kind = kind
        return next
    }

    private func field<T>(_ path: WritableKeyPath<LEDEffectEdit, T>) -> Binding<T> {
        Binding(get: { edit[keyPath: path] }, set: {
            var next = edit
            next[keyPath: path] = $0
            value = next
        })
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 8) {
            Text(title).font(.caption).frame(width: 56, alignment: .leading)
            content()
        }
        .frame(height: 25)
    }

    private func speedRow(_ selection: Binding<LEDEffectSpeed>) -> some View {
        row("속도") {
            Picker("속도", selection: selection) {
                Text("빠르게").tag(LEDEffectSpeed.fast)
                Text("보통").tag(LEDEffectSpeed.normal)
                Text("느리게").tag(LEDEffectSpeed.slow)
                Text("직접 입력").tag(LEDEffectSpeed.custom)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private func durationRow(_ title: String, _ text: Binding<String>) -> some View {
        row(title) {
            TextField("\(title) 시간", text: text)
                .textFieldStyle(.roundedBorder)
                .frame(width: 82)
            Text("ms").font(.caption).foregroundStyle(.secondary)
        }
    }
}
