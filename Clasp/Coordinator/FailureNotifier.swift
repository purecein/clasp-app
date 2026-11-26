//
//  FailureNotifier.swift
//  Clasp
//

import ClaspDevice
import Foundation
import OSLog
import UserNotifications

/// 동작 실행 실패 알림(설계 7장 "표시를 꺼 두었으면 알림 1회").
///
/// 해석: 실패 1건마다 알림 1개를 보낸다(재시도·반복 알림 없음). 같은 키가 연속으로 실패하면 알림 식별자를 키 ID로 같게 해
/// 알림 센터에서 앞의 것을 교체하므로 쌓이지 않는다.
/// 권한: 첫 실패 때 권한을 요청한다(앱 시작 때 묻지 않음). 거부했거나 요청이 실패하면 알림 없이 action 로그만 남긴다.
/// 이 앱은 메뉴바 전용(LSUIElement)이므로 앞에 떠 있어도 배너가 보이도록 willPresent에서 .banner를 돌려준다.
@MainActor
final class FailureNotifier: NSObject, UNUserNotificationCenterDelegate {
    private var delegateSet = false

    func notify(keyID: Int, title: String, body: String) {
        Task { await post(keyID: keyID, title: title, body: body) }
    }

    private func post(keyID: Int, title: String, body: String) async {
        let center = UNUserNotificationCenter.current()
        if !delegateSet {
            center.delegate = self
            delegateSet = true
        }
        var settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            do {
                let granted = try await center.requestAuthorization(options: [.alert])
                Logger.action.info("알림 권한 요청 결과: \(granted ? "허용" : "거부", privacy: .public)")
            } catch {
                Logger.action.error("알림 권한 요청 실패: \(error.localizedDescription, privacy: .public)")
            }
            settings = await center.notificationSettings()
        }
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            Logger.action.warning("알림 권한 없음: 알림 없이 로그만 남김 (\(title, privacy: .public): \(body, privacy: .public))")
            return
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: "clasp.failure.key\(keyID)", content: content, trigger: nil)
        do {
            try await center.add(request)
        } catch {
            Logger.action.error("알림 보내기 실패: \(error.localizedDescription, privacy: .public)")
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner]
    }
}
