//
//  AppPluginsView.swift
//  Clasp
//

import AppKit
import SwiftUI

struct AppPluginsView: View {
    let manager: PluginManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("앱 플러그인").font(.title3.bold())
                    Text("Clasp에 포함된 플러그인을 설치하면 대상 앱의 메뉴에서 해당 기능을 실행할 수 있습니다.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                location
                pluginCard
                if let error = manager.operationError {
                    Label(error, systemImage: "exclamationmark.circle.fill")
                        .font(.callout).foregroundStyle(.red)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("• Lightroom Classic은 시작할 때 플러그인을 불러옵니다. 실행 중 설치·업데이트·제거했다면 다시 시작해야 반영됩니다.")
                    Text("• 처음 설치하면 플러그인이 켜진 상태로 불러와집니다.")
                    Text("• 이 폴더에 설치한 플러그인을 제거하려면 Clasp의 제거 버튼을 사용하세요.")
                }
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .onAppear { manager.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            manager.refresh()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didLaunchApplicationNotification)) { _ in
            manager.refreshRunningApps()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didTerminateApplicationNotification)) { _ in
            manager.refreshRunningApps()
        }
    }

    private var location: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("설치 위치").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Text(PluginManager.location)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
                Button { manager.perform(.openFolder) } label: {
                    Label("Finder에서 열기", systemImage: "folder")
                }
            }
            Text("플러그인이 없어도 열 수 있습니다. 폴더가 없으면 만든 뒤 엽니다.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var pluginCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                Text("LrC")
                    .font(.caption.bold())
                    .frame(width: 40, height: 40)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 9))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Clasp 플러그인 for Lightroom Classic").font(.headline)
                    Text("제공 메뉴: 파일 › 플러그인 추가 기능 › 크롭 4:5")
                        .font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        if let status = manager.status {
                            let color: Color = status == .updateAvailable ? .accentColor : .secondary
                            Text(status.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(color)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(color.opacity(0.13), in: Capsule())
                        }
                        if let version = manager.bundledVersion {
                            Text("Clasp에 포함 \(version.description)")
                        }
                        if let version = manager.installedVersion {
                            Text("설치됨 \(version.description)")
                        }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if manager.status == .notInstalled {
                    Button("설치") { manager.perform(.install) }.buttonStyle(.borderedProminent)
                }
                if manager.status == .updateAvailable {
                    Button("업데이트") { manager.perform(.update) }.buttonStyle(.borderedProminent)
                }
                if manager.canRemove {
                    Button("제거", role: .destructive) { manager.perform(.remove) }
                        .foregroundStyle(.red)
                }
            }
            if let error = manager.statusError {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.callout).foregroundStyle(.red)
            }
            if let warning = restartWarning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color.orange.opacity(0.17), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary))
    }

    private var restartWarning: String? {
        if manager.needsRestart {
            return "변경 사항을 반영하려면 Lightroom Classic을 다시 시작해야 합니다."
        }
        guard manager.lightroomIsRunning else { return nil }
        return "Lightroom Classic이 실행 중입니다. 플러그인 변경 후 Lightroom Classic을 다시 시작해야 반영됩니다."
    }
}
