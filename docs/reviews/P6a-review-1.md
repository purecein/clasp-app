# P6a 검증 보고 1

- 대상: 6016c73..71bbafa (`[P6a] BindingStore, ActionExecutor, Coordinator, 일시 정지`)
- 판정: **수정 필요** (주요 1건)

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | clean build 성공, Swift 경고 없음. 테스트 성공(BindingStoreTests 11개, PressDecisionTests 8개 포함) |
| D2: 미실행·앞에 없으면 아무것도 안 함 | 확인 | `PressDecision.decide`: 바인딩 없음 → 동작 미지정 → 앱 실행 안 됨 → 앱이 앞에 없음 → 실행. 실행이 아니면 결과만 내보내고 보내지 않는다 |
| D2: 실행·활성화 코드 없음 | 확인 | grep 결과 activate·open·AXRaise·kAXFrontmost는 `MenuBarContent.swift:67`의 Clasp 설정 창 `NSApp.activate()`뿐이다(대상 앱 아님). ActionExecutor는 `postToPid`와 AXPress만 쓴다 |
| D2: 최전면 PID로 전송 | 확인 | 키를 누른 시점에 `NSWorkspace.frontmostApplication`의 bundleId·PID를 읽고 그 PID로 보낸다. 보내기 직전(keySequence는 단계마다)에도 최전면인지 다시 확인한다 |
| 6.1 스키마와 모델 | 확인 | 필드 이름이 6.1과 같다(schemaVersion, activeDeviceId, led.offColor, ui.pressHud, pause.keepOnRelaunch/paused, devices[].id/driver/match/keys/bindings, binding.keyId/app{bundleId,name}/action/ledColor). 기본값 pressHud true, keepOnRelaunch true, paused false, offColor 000000. keys와 bindings가 분리되어 있다. action null = 동작 미지정. 동작 형식은 사용자 결정과 같다 |
| 저장 원자성 | 확인 | 같은 폴더의 임시 파일에 쓰고 `replaceItemAt`으로 교체한다. 실패하면 임시 파일을 지우고 원본을 유지한다. 테스트가 있다 |
| 손상 파일 처리 | 확인 | 파싱 실패·최상위가 객체 아님은 `.broken-<날짜>`, 지원하지 않는 schemaVersion은 `.unsupported-<날짜>`로 백업하고 기본값으로 시작한다. 백업을 못 하면 저장을 막는다. 항목 단위 오류는 그 항목만 빼고 원본을 보존한다 |
| Q3 | **일부 설계와 다름** | 입력 차단 유지(EventSuppressor는 손대지 않음), 동작 실행 없음, 키 누름 표시 없음(결과를 내보내지 않음), 다시 시작하면 24키 강제 전체 쓰기, 일시 정지 중 재연결·앱 알림에도 LED를 켜지 않음, pause.paused 저장, keepOnRelaunch에 따라 이어감. 다만 일시 정지 때 끄기가 "바뀐 키만"이다(아래 주요 1) |
| 결과 6종 | 확인 | `PressOutcome`: 실행됨, 앱 실행 안 됨, 앱이 앞에 없음, 바인딩 없음, 동작 미지정, 실행 실패(이유). 4종은 PressDecisionTests가, 실행됨·실행 실패는 Coordinator가 실행 결과를 옮겨 만든다 |
| 7장 동작 실행 실패, 권한 없음 | 확인 | 실패는 알림 1건(같은 키는 교체). P6b 전까지는 pressHud와 관계없이 이 경로다. 손쉬운 사용 권한이 없으면 보내지 않고 "손쉬운 사용 권한 없음" 실패와 알림 |
| EventSuppressor 탭 재활성화 | 확인(코드 변경 없음) | `tapDisabledByTimeout`/`ByUserInput`에서 보관한 같은 포트로 `tapEnable(true)`를 부르고 로그를 남긴다. 이벤트는 통과로 돌려준다. 포트는 메인 런루프에서만 바뀌고, nil이 되는 것은 stop() 뒤뿐이다 |
| P1b 메뉴 | 확인 | `#if DEBUG` "개발" 메뉴로 줄이고 메뉴 구조 덤프만 남겼다. 시험 실행 코드는 지웠다 |
| 범위 밖 변경 | 없음 | |

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 주요 | Clasp/Coordinator/LEDSynchronizer.swift `setPaused` / `runLoop` | 설계 6.4 "일시 정지: 24키 LED 끔", Q3. P5에서 사용자가 종료·연결 시 "설계 문구대로 24키 모두"를 고른 결정과 같은 경우 | 일시 정지 때 바뀐 키만 끈다 | 일시 정지 때도 ledState와 관계없이 24키 모두에 000000을 쓴다(force) |
| 경미 | docs/progress.md:431 | - | "xcodebuild 기본 구성은 Release라 CLAUDE.md 명령으로 빌드한 앱에는 개발 메뉴가 없다"는 틀렸다. 메인 세션 확인: `-scheme Clasp`로 빌드하면 CONFIGURATION=Debug이고 Build/Products/Debug에 만들어진다 | 문장을 고친다 |
| 경미 | ClaspTests | - | 실행 결과(성공/건너뜀/실패) → PressOutcome 변환은 Coordinator 안에 있어 단위 테스트가 없다 | 순수 함수로 빼서 테스트하면 좋다(선택) |
