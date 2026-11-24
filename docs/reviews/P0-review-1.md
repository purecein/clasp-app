# P0 검증 보고 1

- 대상: 3d9b352..87f2804 (`[P0] 메뉴바 앱 골격, 로거, 테스트 타깃, 진행 문서`)
- 판정: **통과**

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 최소 macOS 27.0 | 확인 | 빌드 산출물 Info.plist `LSMinimumSystemVersion` 27.0, 세 타깃 모두 `MACOSX_DEPLOYMENT_TARGET` 27.0 |
| Swift 6 언어 모드 | 확인 | 세 타깃 `SWIFT_VERSION` 6 |
| App Sandbox 끔 | 확인 | `ENABLE_APP_SANDBOX` NO, 서명된 앱 엔타이틀먼트에 `com.apple.security.app-sandbox` 없음 |
| LSUIElement | 확인 | Info.plist `LSUIElement` true |
| 서명 (설계 5.4) | 확인 | Automatic, Apple Development. `codesign`: Authority=Apple Development, TeamIdentifier=9A24SJT32H, hardened runtime |
| macOS 전용 | 확인 | `SUPPORTED_PLATFORMS`/`SDKROOT` macosx, iOS·visionOS 키 제거 |
| 폴더 구조 (설계 5.1) | 확인 | Clasp/UI, Clasp/Coordinator(.gitkeep), Clasp/Domain, 장치 계층은 프레임워크 ClaspDevice(기본 격리 없음). 이유가 progress.md에 있음 |
| 빌드 명령 | 확인 | `clean build` → BUILD SUCCEEDED, Swift 경고 없음(AppIntents 메타데이터 생략 안내만) |
| 테스트 명령 | 확인 | TEST SUCCEEDED, `ClaspDeviceTests/moduleLoads()` 통과 |
| CLAUDE.md 내용 | 확인 | 지시한 원문과 비교했을 때 다른 곳은 빌드·테스트 줄(확정 명령으로 바꿈) 하나뿐 |
| implementer.md | 확인 | model: sonnet, 역할 문장이 지시와 같음 |
| OSLog | 확인 | subsystem "Clasp", category device/input/action/led/ui, Clasp/Logging.swift 한 곳에 있음 |
| 메뉴 항목 | 확인 | 허용 여부 표시, "손쉬운 사용 권한 요청", "설정…"(빈 Settings 창), "종료" |
| 메뉴 열 때 갱신 | 코드 확인, 실행 미확인 | `NSMenu.didBeginTrackingNotification`을 관찰할 때마다 `AXIsProcessTrusted()`를 호출하고, 폴링은 없음. 메인 세션이 System Events로 메뉴를 열어 보려 했으나 osascript에 손쉬운 사용 권한이 없어(-1719) 실행 확인은 하지 못함 → 사용자 확인 3에서 본다 |

## 공통 점검
- 단계 범위 밖 변경: 없음. 지시대로 hidprobe2.swift를 docs/reference/로 옮기고 xcuserdata를 추적에서 뺀 것만 있다.
- 설계와 다른 구현: 없음. 장치 계층을 별도 모듈로 둔 이유가 기록되어 있다.
- Swift 6 동시성: 경고·오류 없음. `AccessibilityPermission`은 @MainActor이고, 관찰 Task는 `isolated deinit`에서 취소한다.
- 메인 스레드 밖 UI 접근: 없음.
- 콜백·런루프·IOKit 리소스: 해당 없음. 알림 관찰 Task는 해제된다.
- 설계 7장 "손쉬운 사용 권한 없음": 메뉴에 허용 여부를 표시하고 요청 항목이 있다. 동작 실행 대신 권한 안내를 하는 부분은 이후 단계에서 다룬다.
- 비공개 API: 사용 없음.

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미 | Clasp/Domain/AccessibilityPermission.swift:23 | [검증] "메뉴를 열 때마다 갱신" | 메뉴 추적이 시작된 뒤에 상태가 바뀌므로, SwiftUI가 열려 있는 메뉴 항목을 즉시 다시 그리지 않으면 표시가 한 번 늦을 수 있다(미확인) | 사용자 확인 3에서 늦게 반영되면 implementer에게 갱신 방식을 바꾸게 한다(예: NSMenuDelegate `menuNeedsUpdate`) |
| 경미 | Clasp/ClaspApp.swift:13 | 설계 8.1 아이콘 상태 | 메뉴바 아이콘이 SF Symbol "keyboard" 임시값이다 | 상태별 아이콘은 이후 단계에서 정한다 |
