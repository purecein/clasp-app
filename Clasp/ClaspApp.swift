//
//  ClaspApp.swift
//  Clasp
//

import AppKit
import ClaspDevice
import Darwin
import Dispatch
import OSLog
import SwiftUI

/// 종료 시 24키 LED를 끄기 위해(D6) 종료를 잠시 미룬다. willTerminate 뒤에는 비동기 쓰기가 끝나기 전에 프로세스가 끝난다.
@MainActor
final class ClaspAppDelegate: NSObject, NSApplicationDelegate {
    private var signalSources: [DispatchSourceSignal] = []
    private var terminationInProgress = false
    private var waitingForAppKit = false
    private var terminationApproved = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        for number in [SIGTERM, SIGINT] {
            // 기본 종료를 막고 신호 처리는 메인 큐에서 비동기로 시작한다.
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { [weak self] in
                MainActor.assumeIsolated {
                    Logger.ui.info("종료 신호 \(number, privacy: .public)")
                    self?.requestTermination(NSApp)
                }
            }
            signalSources.append(source)
            source.activate()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        signalSources.forEach { $0.cancel() }
        signalSources.removeAll()
    }

    /// Dock 아이콘 클릭(설정 창이 열려 .regular인 동안만 있다): 최소화된 설정 창을 다시 보인다.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let window = SettingsModel.current?.window {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return false
        }
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if terminationApproved { return .terminateNow }
        waitingForAppKit = true
        requestTermination(sender)
        return .terminateLater
    }

    /// 메뉴와 신호는 소등 뒤 NSApp.terminate를 호출해 메인 큐에서 모달 종료 대기를 시작하지 않는다.
    func requestTermination(_ sender: NSApplication) {
        guard !terminationInProgress, !terminationApproved else { return }
        terminationInProgress = true
        Task { self.confirmAndTurnOff(sender) }
    }

    private func confirmAndTurnOff(_ sender: NSApplication) {
        // Q4: 설정 창에 저장하지 않은 변경이 있으면 종료 전에 묻는다. 취소·저장 실패면 종료하지 않는다.
        if let settings = SettingsModel.current, settings.hasChanges, settings.window != nil {
            settings.confirmTermination { leave in
                if leave { self.turnOffAndTerminate(sender) }
                else { self.finishTermination(sender, approved: false) }
            }
        } else {
            turnOffAndTerminate(sender)
        }
    }

    private func turnOffAndTerminate(_ sender: NSApplication) {
        guard let model = KeypadInputModel.current else {
            finishTermination(sender, approved: true)
            return
        }
        model.beginTermination { self.finishTermination(sender, approved: true) }
    }

    private func finishTermination(_ sender: NSApplication, approved: Bool) {
        terminationInProgress = false
        terminationApproved = approved
        if waitingForAppKit {
            waitingForAppKit = false
            sender.reply(toApplicationShouldTerminate: approved)
        } else if approved {
            sender.terminate(nil)
        }
    }
}

/// 첫 실행(D11, 7장 "선택된 장치 없음"): 선택된 장치가 없으면 시작할 때 설정 창을 연다. 설정 창은 장치 선택 화면부터 보인다.
/// 메뉴바 아이콘(label)은 시작할 때 만들어지므로 여기서 연다. 메뉴 내용은 메뉴를 열기 전에는 만들어지지 않는다.
struct FirstRunSettingsOpener: ViewModifier {
    let keypad: KeypadInputModel
    @Environment(\.openSettings) private var openSettings

    func body(content: Content) -> some View {
        content.task {
            guard keypad.coordinator.activeDevice == nil else { return }
            Logger.ui.info("선택된 장치 없음: 설정 창을 장치 선택 화면으로 엶")
            openSettings()
            NSApp.activate()
        }
    }
}

@main
struct ClaspApp: App {
    @NSApplicationDelegateAdaptor(ClaspAppDelegate.self) private var appDelegate
    @State private var accessibility = AccessibilityPermission()
    @State private var keypad = KeypadInputModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(accessibility: accessibility, keypad: keypad, coordinator: keypad.coordinator) {
                appDelegate.requestTermination(NSApp)
            }
        } label: {
            let icon = MenuBarStatus.icon(keypad.menuBarInput)
            Label(icon.accessibilityLabel, systemImage: icon.symbolName)
                .modifier(FirstRunSettingsOpener(keypad: keypad))
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(keypad: keypad, accessibility: accessibility)
        }
        .windowResizability(.contentSize)
    }
}
