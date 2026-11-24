# P1b 검증 보고 1

- 대상: 5a2ff93..0463546 (`[P1b] 요약: 시험용 동작 실행기, p1b-test.json, P1b 시험 메뉴, 메뉴 덤프, 관문 양식`)
- 참고: 첫 구현 시도는 서브에이전트 호출이 중간에 끊겼다(사용자가 중단한 것이 아님). 사용자 결정으로 남은 변경과 생성된 p1b-test.json을 지우고 처음부터 다시 구현했다
- 판정: **통과**

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | clean build 성공, Swift 경고 없음. 테스트 26개 통과(신규 KeystrokePlan 6, MenuPathResolver 10) |
| 대상 앱 활성화 없음 (D2) | 확인 | grep 결과 activate·open·AXRaise·kAXFrontmost가 실행기 경로에 없다. 예외는 두 가지이고 둘 다 대상 앱이 아니다. `NSApp.activate()`(MenuBarContent.swift:51)는 Clasp 설정 창용이다. `activateFileViewerSelecting`(P1bTestModel.swift:89)은 Finder로 설정 파일을 보여 주는 용도다. 키는 `postToPid`로 보내고, 메뉴는 `AXPress`만 쓴다 |
| 수정키 다운/업 순서 | 확인 | KeystrokePlan.swift: 수정키 다운(⌘⌥⇧⌃, 누적 플래그) → 주 키 다운·업(전체 플래그) → 수정키 업(역순, 플래그 감소). 테스트 `multipleModifiersAccumulateAndReleaseInReverse`가 있다 |
| 메뉴 탐색 실패 위치 | 확인 | `MenuLookupError`: 못 찾음은 단계 번호와 그 단계에 보인 제목 목록, AX 오류는 단계·코드·속성을 담는다. 테스트가 있다 |
| 비활성 메뉴 항목 | 확인 | 중간·마지막 항목이 비활성이면 누르지 않고 `.disabled`. 테스트 `disabledIntermediateItemStopsBeforeDescending`, `disabledLastItem`이 있다 |
| 같은 bundleId 여러 개 | 확인 | `firstInstance`: 종료 중인 것을 빼고 launchDate가 가장 이른 것, 없으면 배열 순서가 앞인 것. 근거가 progress.md에 있다. 단위 테스트는 없다(NSRunningApplication에 의존) |
| 권한 없음 처리 (7장) | 확인 | `AXIsProcessTrusted()`가 false면 이벤트·AX를 보내지 않고 "손쉬운 사용 권한 없음" 실패. 메뉴 덤프도 같다. 실행 확인은 하지 않았다(이 Mac은 이미 허용) |
| 스레드·동시성 | 확인 | AX와 키 전송은 `@concurrent` 함수 안에서만 한다. UI 모델은 @MainActor다. AX 메시징 타임아웃 2초 |
| 설정 파일 | 확인 | p1b-test.json에 예시 4개가 생성된다. 메뉴를 열 때마다 다시 읽는다. bundleId(com.apple.logic10, com.adobe.LightroomClassicCC7)는 설치된 앱과 같다 |
| 결과 표시 | 확인 | action 로그(성공 info, 실패 error, `.public`)와 메뉴의 "마지막 결과" 줄 |
| 범위 밖 변경 | 없음 | EventSuppressor·KeypadFinder는 바뀌지 않았다. 프로젝트 파일의 ClaspDevice 항목은 줄 배치만 바뀌었다 |
| 비공개 API | 없음 | 새 코드에 비공개 심볼이 없다 |

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미 | Clasp.xcodeproj/project.xcproj (ClaspTests) | 범위 | 앱 호스트 테스트 타깃 `ClaspTests`를 추가했다. `xcodebuild test`가 Clasp 앱을 띄우므로 테스트 중에 입력 차단 탭이 켜지고 p1b-test.json이 생성된다 | 그대로 둔다. 사용자에게 알린다 |
| 경미 | Clasp/Domain/P1bTestConfig.swift (예시) | D2, 사전조사 "메뉴 언어 [미확인]" | 시스템 언어가 ko-KR이라 Lightroom 메뉴가 한국어일 수 있는데, 예시 경로는 영어("File", "Export with Preset")다 | 관문에서 메뉴 덤프로 확인해 사용자가 고친다 |
| 경미 | P1bActionExecutor.swift (sendKeystroke) | 설계 규정 없음 | 수정키 이벤트를 flagsChanged로 보낸다. 받는 앱에 필요한지는 [미확인] | 관문에서 키 조합이 안 먹으면 이 부분부터 본다 |
