# P7d 검증 보고 1

- 대상: 5167ae4..7ac47c6 (`[P7d] 요약`)
- 판정: **통과**

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | Debug 빌드·테스트 성공, Release 구성 빌드 성공, Swift 경고 없음. MenuBarStatusTests 추가 |
| 일반 화면 즉시 반영·저장, 메뉴바와 같은 값 | 확인 | 키 누름 표시·일시 정지 이어가기는 Coordinator.persist로 바로 저장한다. 메뉴바 바로가기와 같은 config 값을 읽는다. implementer 실행 확인: 토글이 바로 config.json에 저장되고, 메뉴에서 켜면 화면 토글도 바뀐다 |
| 로그인 항목 상태를 시스템에서 읽는지 | 확인 | `SMAppService.mainApp`의 register/unregister로 관리하고 설정 파일에 두지 않는다. 화면을 열 때 `status`(notRegistered/enabled/requiresApproval/notFound)를 읽는다. 앱이 스스로 등록하지 않는다. 등록 전 Debug 빌드에서 status가 `notFound`로 나왔는데, 정상인지는 [미확인]이다 |
| 메뉴바 항목·아이콘 (8.1, 화면 설계 1절) | 확인 | 장치 줄, 입력 차단 줄, (권한 없을 때) 안내와 "시스템 설정 열기…", 키 누름 표시, 일시 정지/다시 시작, 설정…, Clasp 종료. 아이콘 4상태는 순수 함수로 계산하고 테스트가 있다. 우선순위는 경고 > 일시 정지 > 장치 미연결 > 평상시. 경고는 권한 없음, 탭 생성 실패, 비공개 심볼 없음, 쓰기 에코 실패, 설정 파일 문제, 같은 장치 2대 이상 |
| 진단 메뉴가 배포 빌드에 남지 않는지 | 확인 | 8.1에 없는 항목은 모두 `#if DEBUG` "개발" 메뉴로 모았다. 메인 세션 확인: Release 바이너리에 DevMenu·DeviceDiagnosticsMenu·previewPressHud·setBlocking·setDiagnostics·runLEDTest·dumpMenu 심볼이 0개다(Debug에는 있음, MenuBarContent·GeneralSettingsView는 Release에도 있음). implementer의 문자열 grep 근거는 Swift가 짧은 문자열(15바이트 이하)을 바이너리에 문자열로 두지 않아 약하다("Clasp 종료"도 0건). 그래서 심볼로 다시 확인했다. Release에서 입력 차단은 항상 켬(D1-R1) |
| 권한이 생겼을 때 탭을 만드는 경로, 반복 없음 | 확인 | 트리거는 메뉴 열림, 앱 활성화, 설정 창 표시, 장치 변화다(폴링 없음, N2). `TapRetryPolicy`는 세 권한 상태 중 하나가 마지막 시도 때와 달라졌을 때만 다시 만든다. 로그도 상태가 바뀔 때만 남는다 |
| 시작 권한 로그 | 확인 | 시작 때 AXIsProcessTrusted, IOHIDCheckAccess(ListenEvent), CGPreflightListenEventAccess와 탭 생성 결과를 input 로그로 남긴다 |
| config.json | 확인 | SHA-256이 작업 전과 같다 |
| 범위 밖 변경 | 없음 | 메뉴 "종료"를 화면 설계대로 "Clasp 종료"로 바꿨다 |

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미 | Clasp/UI/MenuBarContent.swift | 7장, 5.4 | 시스템 설정에서 허용한 직후에는 Clasp를 활성화하거나 메뉴를 열기 전까지 입력 차단이 시작되지 않는다. 문서화된 권한 변경 알림이 없어서 생긴 한계이고, 폴링을 넣지 않는 쪽(N2)을 택했다 | 사용자 확인 4에서 실제 불편 정도를 보고 Chat에서 정한다 |
| 경미 | Clasp/Domain/AccessibilityPermission.swift | 5.4 | Release에는 권한 요청 프롬프트(AXIsProcessTrustedWithOptions prompt)가 없고 "시스템 설정 열기…"만 있다(화면 설계 1절 C대로). 한 번도 프롬프트를 띄운 적 없는 빌드는 시스템 설정 목록에 Clasp가 없을 수 있다([미확인]) | 사용자 확인 4 결과로 정한다 |
| 경미 | Clasp/Domain/LoginItem.swift | 8.6 | 등록 전 status가 notFound로 나온다. 토글은 막지 않아 켜 보면 결과가 표시된다 | 사용자 확인 1에서 본다 |
