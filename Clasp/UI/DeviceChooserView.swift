//
//  DeviceChooserView.swift
//  Clasp
//

import ClaspDevice
import SwiftUI

/// 장치 선택 화면(설계 8.4, 화면 설계 2절). 설정 창 안에서 키 편집 화면을 대신한다.
/// 좌측: 인식된 장치 목록 / 우측: 선택한 장치 정보, 드라이버, 응답 확인 / 하단: 취소, 이 장치 사용.
struct DeviceChooserView: View {
    @Bindable var model: DeviceChooserModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                listColumn
                    .frame(width: 480)
                Divider()
                detailColumn
                    .frame(maxWidth: .infinity)
            }
            Divider()
            bottomBar
        }
        .frame(minWidth: 960, minHeight: SettingsView.minBodyHeight + 90)
        .onAppear { model.prepare() }
    }

    // MARK: 좌측

    private var listColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("사용할 장치").font(.title3.bold())
            Text("연결된 HID 장치 중에서 Clasp가 쓸 키패드를 고릅니다").font(.callout).foregroundStyle(.secondary)
            HStack {
                Text("인식된 장치").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Toggle("모든 HID 장치 보기", isOn: $model.showAll)
                    .toggleStyle(.switch).controlSize(.small)
            }
            .padding(.top, 6)
            if model.keypad.hasStoredSelection, !model.keypad.selectedConnected {
                Label("선택한 장치가 연결되어 있지 않습니다", systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.orange)
            }
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(model.listed, id: \.key) { device in row(device) }
                    if model.listed.isEmpty {
                        Text("후보 장치가 없습니다. 키패드를 연결하세요")
                            .font(.callout).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity).padding(.top, 24)
                    }
                }
            }
            Text(model.showAll ? "필터 없음: 인식된 모든 HID 장치"
                 : "기본 필터: 키보드 인터페이스와 벤더 정의 인터페이스를 함께 가진 장치")
                .font(.caption).foregroundStyle(.tertiary)
        }
        .padding(24)
    }

    private func row(_ device: PhysicalDevice) -> some View {
        let id = device.identity
        let selected = device.key == model.selectedKey
        return Button { model.select(device.key) } label: {
            HStack(spacing: 12) {
                Image(systemName: "keyboard").font(.title2).frame(width: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(id.product ?? "(제품명 없음)").font(.body.weight(.semibold))
                    Text("\(id.manufacturer ?? "제조사 미보고") · VID \(Self.hex4(id.vendorID)) · PID \(Self.hex4(id.productID))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if model.isInUse(device) {
                    Text("사용 중").font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Capsule().fill(Color.green.opacity(0.2)))
                        .foregroundStyle(.green)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Color.accentColor.opacity(0.14) : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: selected ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    // MARK: 우측

    private var detailColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("선택한 장치").font(.title3.bold())
            if let device = model.selectedDevice {
                info(device)
                if model.sameIdentityCount > 1 {
                    Label("같은 식별 정보의 장치가 \(model.sameIdentityCount)대 연결되어 있습니다. 구분할 수 없어 먼저 인식된 1대만 사용합니다",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.callout).foregroundStyle(.orange)
                }
                Divider()
                driverSection
                responseSection
            } else {
                Text(model.keypad.hasStoredSelection && model.selectedKey != nil
                     ? "선택한 장치가 연결되어 있지 않습니다" : "왼쪽 목록에서 장치를 고르세요")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 4) {
                Text("• 확인 요청(제품명 읽기)은 선택한 장치에만 보냅니다")
                Text("• 다른 장치로 바꾸면 그 장치의 키 이름·바인딩으로 전환됩니다")
                Text("• 이번 버전은 한 번에 장치 1대만 씁니다")
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(24)
    }

    private func info(_ device: PhysicalDevice) -> some View {
        let id = device.identity
        return Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
            infoRow("제품명", id.product ?? "미보고")
            infoRow("제조사", id.manufacturer ?? "미보고")
            infoRow("VID / PID", "\(Self.hex4(id.vendorID)) / \(Self.hex4(id.productID))")
            infoRow("시리얼 번호", id.serial ?? "없음 (보고하지 않음)", dim: id.serial == nil)
            infoRow("인터페이스", DeviceListing.interfacesText(for: device))
        }
    }

    private func infoRow(_ title: String, _ value: String, dim: Bool = false) -> some View {
        GridRow {
            Text(title).font(.callout).foregroundStyle(.secondary)
            Text(value).font(.callout.weight(.medium)).foregroundStyle(dim ? .secondary : .primary)
                .textSelection(.enabled)
        }
    }

    private var driverSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("드라이버").font(.callout.weight(.semibold))
            Picker("드라이버", selection: Binding(get: { model.driverID }, set: { model.setDriver($0) })) {
                Text("선택 안 함").tag(String?.none)
                ForEach(model.drivers) { Text($0.title).tag(Optional($0.id)) }
            }
            .labelsHidden()
            if model.driverSuggested {
                Text("VID/PID가 6x4F와 같아 자동으로 제안됨").font(.caption).foregroundStyle(.secondary)
            } else if model.driverID == nil {
                Text("이 장치는 VID/PID가 6x4F와 달라 드라이버를 직접 골라야 합니다").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var responseSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("응답 확인").font(.callout.weight(.semibold))
            HStack(spacing: 10) {
                Button("다시 확인") { model.runCheck() }
                    .disabled(model.driverID == nil || model.check == .checking)
                switch model.check {
                case .checking:
                    ProgressView().controlSize(.small)
                case .confirmed:
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                case .noResponse, .openFailed, .busy:
                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                case .idle:
                    EmptyView()
                }
                Text(model.checkText).font(.callout)
                    .foregroundStyle(model.check.isFailure ? Color.orange : .primary)
            }
            if model.check.isFailure {
                Text("\"이 장치 사용\"을 누르면 그래도 쓸지 한 번 더 묻습니다").font(.caption).foregroundStyle(.secondary)
                Text("키 입력·LED 제어는 연결 후 동작하지 않을 수 있습니다").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: 하단

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if let message = model.message {
                Text(message).font(.callout).foregroundStyle(.red)
            }
            if !model.keypad.coordinator.canSaveConfig {
                Text("설정 파일 보호 중이라 저장할 수 없습니다").font(.callout).foregroundStyle(.red)
            }
            if model.working { ProgressView().controlSize(.small) }
            Spacer()
            if model.settings.canCloseDeviceChooser {
                Button("취소") { model.settings.closeDeviceChooser() }
                    .disabled(model.working)
            }
            Button("이 장치 사용") { model.requestUse() }
                .keyboardShortcut(.defaultAction)
                .disabled(!model.canUse)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private static func hex4(_ value: Int) -> String {
        let text = String(value, radix: 16, uppercase: true)
        return "0x" + String(repeating: "0", count: max(0, 4 - text.count)) + text
    }
}
