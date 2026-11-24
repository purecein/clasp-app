# P1 검증 보고 1

- 대상: 801c906..ceb8e7c (`[P1] D1 확인: 키패드 registry ID 열거와 EventSuppressor 프로토타입`)
- 판정: **수정 필요** (주요 1건)

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | clean build 성공, Swift 경고 없음. 테스트 9개 통과 |
| 비공개 심볼 격리 | 확인 | `CGEventCopyIOHIDEvent`, `IOHIDEventGetSenderID`는 ClaspDevice/EventSuppressor.swift:135-136에서만 dlsym으로 찾는다. 다른 곳에는 없다(grep) |
| 심볼이 없을 때 | 확인 | 탭을 만들지 않고 `.symbolsMissing`, 경고 로그를 남긴다. 이벤트는 모두 통과한다(EventSuppressor.swift:63-67) |
| IOHID 이벤트 해제 | 확인 | 복사본(+1)을 release한다(EventSuppressor.swift:148) |
| 알 수 없는 sender 통과 | 확인 | `SuppressionPolicy.evaluate`가 nil/0/ID 없음이면 통과시킨다. 테스트가 있다 |
| 다른 키보드를 버리는 조건 | 없음 | 버리는 조건은 sender가 0이 아니면서 A나 B의 registry ID와 같을 때뿐이다 |
| 탭 재활성화 | 확인 | tapDisabledByTimeout/UserInput에서 tapEnable을 부르고 로그를 남긴다(EventSuppressor.swift:178-183) |
| 런루프 등록 | 확인 | 탭 source와 IOHIDManager 모두 메인 런루프 common modes에 등록한다 |
| 진단 로그 내용 | 확인 | keyCode, sender, A, B, matchA, matchB, action이 모두 `.public`으로 남는다 |
| 실행 확인 | 확인 | 실행하면 탭이 시작되고(cghidEventTap), A=0x100003769, B=0x100003768이 열거된다 |
| 종료 시 해제 | **실패** | 아래 주요 1 |

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 주요 | Clasp/Domain/KeypadInputModel.swift:47-52 | P1 [구현] 2 "앱 종료 시 해제", 공통 점검(리소스 해제) | `willTerminateNotification`을 `NotificationCenter.notifications(named:)` async 시퀀스로 받는다. `NSApp.terminate`는 알림을 보낸 뒤 바로 프로세스를 끝내므로 Task가 돌기 전에 종료된다. 실행으로 확인함: `quit app "Clasp"` 후 로그에 "이벤트 탭 중지"와 "KeypadFinder 중지"가 없다. 탭 해제는 OS가 프로세스를 정리해서 일어날 뿐이고, 앱의 해제 코드는 실행되지 않는다 | 종료 처리를 동기로 받는다. 예: `@NSApplicationDelegateAdaptor`의 `applicationWillTerminate`, 또는 `addObserver(forName:object:queue: .main)` 블록에서 `MainActor.assumeIsolated`로 `shutdown()`. 고친 뒤 실행·종료해서 두 로그가 남는지 확인한다 |
| 경미 | Clasp.xcodeproj/project.xcproj:90 | P0 별도 모듈 판단 | ClaspDevice를 `MACH_O_TYPE=staticlib`로 정적 링크한다. 설계 문서는 링크 방식을 정하지 않아 설계 위반은 아니다. 이유는 progress.md에 적혀 있다 | 그대로 둔다. 사용자에게 알린다 |
| 경미 | docs/gates/P1-result.md | P1 [사용자 확인] 4 | "입력 차단 끔 / Clasp 종료 후 A~X 입력" 결과를 적을 칸이 없다 | 메인 세션이 양식에 칸을 추가한다 |
