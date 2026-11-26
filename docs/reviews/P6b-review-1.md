# P6b 검증 보고 1

- 대상: d4e2fd3..b4b67a6 (`[P6b] PressHUD, 화면 선택, 메뉴 토글, 알림 조건`)
- 판정: **통과**

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | clean build 성공, Swift 경고 없음. 테스트 성공(PressHUDTests 7개 포함) |
| 키 입력·포커스를 가져가지 않음, 클릭 통과 | 확인 | `PressHUDPanel`: borderless + nonactivatingPanel, `canBecomeKey`/`canBecomeMain` false, `ignoresMouseEvents` true. 띄울 때는 `orderFrontRegardless()`만 쓴다. grep 결과 makeKey·activate는 Clasp 설정 창 `NSApp.activate()`(MenuBarContent.swift:73)뿐이다 |
| 모든 Spaces·전체 화면 위 | 코드 확인 | level `.statusBar`, collectionBehavior `canJoinAllSpaces`·`fullScreenAuxiliary`·`stationary`·`ignoresCycle`. 실제 전체 화면 위 표시는 사용자 확인 3 |
| 대상 앱이 최전면으로 남음 (D2) | 확인 | implementer 실행 확인: 미리보기 뒤 100/500/1500ms에 최전면 앱이 바뀌지 않았다. 패널이 활성화되지 않는 구성과 맞는다 |
| 화면 선택 (Q6) | 확인 | `CGWindowListCopyWindowInfo`에서 대상 앱 PID의 가장 앞 창(layer 0)을 찾고, 겹친 넓이가 가장 큰 화면을 고른다. 창이 없거나 어느 화면과도 겹치지 않으면 마우스가 있는 화면, 그것도 없으면 첫 화면. 소유 PID·bounds만 읽어 화면 기록 권한이 필요 없다. CG→AppKit 좌표 변환이 있다. 순수 함수 테스트가 있다 |
| 표시 안 함 조건 3가지 | 확인 | `PressHUDPolicy.shouldShow(pressHudEnabled, paused, settingsWindowOpen)` 한 곳에서 판단하고 테스트가 있다. 일시 정지 중에는 Coordinator가 결과를 내보내지 않는다. 일시 정지로 바꾸거나 표시를 끄면 떠 있던 표시를 즉시 닫는다 |
| 결과 6종 표시 | 확인 | 문구와 색이 clasp-ui.html 7절과 같다(실행됨 / 앱 실행 안 됨 · 동작 안 함 / 앱이 앞에 없음 · 동작 안 함 / 바인딩 없음 / 실행 실패 · 이유). 바인딩이 없으면 "키 N"과 기본색 #636366. "동작 미지정 · 동작 안 함"은 화면 설계에 그림이 없어 같은 형식으로 정했다 |
| 교체, 상수 | 확인 | 새 누름은 타이머와 페이드를 끊고 바로 바꾼다(generation 카운터). 상수는 `PressHUDConfig`에 모았다: 표시 1200ms, 실행 실패 2200ms, 페이드 0.25초, 360×150 |
| 실행 실패 알림 중복 없음 | 확인 | 알림은 `!config.ui.pressHud`일 때만 보낸다. 표시가 켜져 있으면 표시가 알림을 대신한다(D13·7장) |
| 메뉴 토글·저장 | 확인 | "키 누름 표시" 토글이 기존 persist(원자적 저장)로 ui.pressHud를 저장한다. 8.6 "일반 설정은 바꾸는 즉시 반영"과 맞는다 |
| config.json | 확인 | 사용자가 넣은 바인딩이 보존되어 있다(keyId 8개 = keys 4 + bindings 4). pressHud true |
| 범위 밖 변경 | 없음 | KeyPressResult에 appBundleId를 더한 것은 화면 선택에 필요한 범위다 |

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미 | Clasp/Coordinator/Coordinator.swift `emit` | 7장 | 표시가 켜져 있고 설정 창이 열린 사이에 끝난 실행 실패는 표시도 알림도 없이 로그만 남는다. 설정 창이 열려 있으면 키 누름 시점에 이미 걸러지므로 실제로는 거의 생기지 않는다 | P7a에서 settingsWindowOpen을 연결할 때 다시 본다 |
| 경미 | - | - | 표시 모양·전체 화면·두 번째 화면은 실행해서 보지 못했다(스크린샷 실패) | 사용자 확인에서 본다. DEBUG "개발 › 키 누름 표시 미리보기"로 6종을 바로 볼 수 있다 |
