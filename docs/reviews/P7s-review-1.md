# P7s 검증 보고 1

- 대상: 4d6a53d + working tree(P7s staged 7 + docs 사용자 미커밋). 단계: **P7s 설정 창 사이드바 + 키 상세 동작/LED 탭(화면 구조만)**
- 판정: **통과**(오케스트레이터 최종 판단; verifier 참고 통과.) **차단·주요 없음.** 경미 4. 
- 빌드·테스트: Debug·Release `BUILD SUCCEEDED`, Swift 6 경고·오류 0, **전체 232 통과/0 실패/0 스킵**(기존 225 + `SettingsScreenTests` 7). verifier 소스·파일 무수정. (CLI xcodebuild; xcode-tools MCP 미사용.)

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| **[먼저]** v0.25 | 확인 | docs/clasp-design.md **0.25**≥0.25; docs/clasp-ui.html **"설계 문서 v0.25 기준"**. 중단·덮어쓰기 조건 아님. 사용자 미커밋 v0.25 보존. |
| 기능 무추가·구조만 | 확인 | `ActionKind` 4종(동작없음/키조합/키순서/메뉴) 불변; **P7g(LED 효과)/P7h(앱 열기 D15)/D12/D14 미구현**; LED 탭=지금 색만(D10·HEX·③); 멀티 LED=색; `config.json`/`schemaVersion`, `keyCount`, LED 쓰기, `Coordinator`/`ClaspDevice`/`LEDPolicy`/`MenuBarStatus`/`SettingsDraft`/`KeyEdit`/`BulkEdit`/`DeviceChooserModel`/`ActionEditorView`/`KeyGridView`/`MenuBarContent`/`SettingsWindowTracker`/`CloseGuard`/`ActivationPolicyController`/`ClaspApp` **무변경**. |
| 사이드바 4 + 기본 키 배치 | 확인 | `SettingsScreen.keyLayout(기본)/.device/.appPlugins/.general`; `screen`,`effectiveScreen`,`selectScreen`. 기존 상단 링크·별도 창/시트→사이드바. |
| 사이드바 하단 상태 원천(8.1) | 확인 | `keypad.menuBarInput`+`MenuBarStatus.deviceLine/blockingLine/deviceSubline`, 장치명·**연결 상태**·**입력 차단 상태**, `accessibilityTrusted`→**경고+"시스템 설정 열기"**(`AccessibilityPermission.openSystemSettings`); 메뉴바 `MenuBarContent` 동일 원천. |
| 제목+장치 드롭다운, 권한 배너 상단 | 확인 | 키 배치 상단; `connectionState`/`stateText`; 드롭다운→장치화면(D11); 배너 내용 상단(`!accessibility.isTrusted`). |
| 키 배치 6×4 + 키 찾기 | 확인 | `KeyGridView` 무변경; 칸·Key ID·이름·앱·동작·색·LED·키 찾기(Q5, 1.2s 초록 점선). |
| 키 상세 머리+동작/LED+공통+유지+Q1점 | 확인 | 머리(탭 밖 D9): 키번호·행·열·대상 앱 실행·LED·키 이름; **동작(기본)/LED** 탭; **마지막 탭 유지**(키 선택·사이드바 이동); 동작 탭(앱·종류·편집·②①); LED 탭(색·③); **공통 바인딩 삭제 + 하단 저장영역 Q4**; **동작 미지정 동작 탭 주황 점 Q1**. |
| 여러 키 D8+Q2 | 확인 | 같은 두 탭; 동작=앱, LED=색; 선택한 키에 적용; `applyBulk`/`bulkPlan`/`pendingBulk`/Q2 무변경; 키 이름 제외; 여러 값. (clasp-ui4절 적용 위치/효과는 범위; 아래 경미.) |
| draft 유지 + Q4 | 확인 | 탭·사이드바 이동 유지; `edit didSet→draft`; `markSaved`/`cancel`; **장치 전환 Q4 + `deviceSwitched`(재생성)**; **창 닫기 Q4**(`askBeforeLeaving`/`CloseGuard`/`confirmTermination`); **창 닫힘만 draft 폐기**; **사이드바 이동만으로 안 묻는다**; `hasChanges`/`blockingProblem`/`canSave`; `cancelLEDPreview`/`trialStatus`. |
| N1 + Q5 그대로 | 확인 | `ActivationPolicyController` `.regular/.accessory`, `SettingsWindowTracker`, `CloseGuard`, `ClaspAppDelegate`, `NSApp.activate`, `settingsWindowOpen`, `onKeyFound`, `keyFound`, 일시정지 중 키 찾기, 동작·표시 차단(Q5/Q7). |
| 장치화면 8.4 + 앱 플러그인 + 일반 8.6 | 확인 | `DeviceChooserView`/`DeviceChooserModel` 사이드바(무변경; Q4/응답확인/D11); **앱 플러그인 L4 빈 화면**; `GeneralSettingsView` 즉시반영(Q4 키편집만). |
| **공통 점검** | 확인 | 범위 밖 없음(7파일); 설계차+이유(P7g/P7h/D12/D14/D15 정상 미구현·clasp-ui4절·L4·`screen/effectiveScreen` 등가); **Swift6 0/메인 스레드 밖 UI 없음**(`@MainActor`/`@Bindable`/`@Observable`/`@State`, Combine 무추가); **리소스 해제**(신규 리소스 없음; observers/`isolated deinit`/`CloseGuard`/`SettingsWindowTracker.detach`/`foundTask.cancel` 유지); **7장 Q4·Q5·N1·D11·권한·보호·Q1·Q2·Q3**; **비공개 API `EventSuppressor` 밖 없음**(`CGEventCopyIOHIDEvent`/`IOHIDEventGetSenderID` `dlsym`, 없으면 끔). |

## 문제

| 심각도 | 파일:줄 | 근거 설계 절 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미 | (요구 문구) | 8.1; 메뉴바 원천 | 요구가 `MatchBarStatus`를 들지만 **코드·문서에 그 심볼 없음**(`grep` 0). 실제는 `MenuBarStatus`. 사이드바 원천은 메뉴바와 동일(요구 충족). | 요구 문구를 `MenuBarStatus`로 보거나 신규 심볼 추가할지 오케스트레이터 확인. (P7s 임의 추가 안 함.) |
| 경미 | `Clasp/UI/SettingsModel.swift` keyFound; `KeyGridView` | Q5; 8.2; P7s Q5 "사이드바 어디든" | 키 찾기 **선택·기능은 스크린 무관**; 단 **초록 점선 표시**는 키 배치 격자에만. 다른 사이드바 화면에선 `screen` 자동 복귀 안 함. 기능 안 깨짐. | 원문이 "사이드바 어디든 즉시 표시/키 배치 복귀" 요구하면 보강. 현재는 키 배치 복귀 시 표시. (GUI 미실행.) |
| 경미 | 설계 v0.25 8.2; clasp-ui v0.25 3/3-1/4/8 | P7g/P7h/D12/D14/D15 | 문서엔 LED 효과·앱 열기·4종·멀티 효과·D12·앱플러그인 전체가 그려져 있으나 **P7s는 구조만 + LED 탭 색만 + 멀티 LED=색 + 앱플러그인 L4 빈 화면**. | **P7g/P7h/L4에서.** (progress 사유; P7s 범위 정상.) |
| 경미 | `BulkEditorView` 선택 적용; clasp-ui 4절 | Q4/D8; clasp-ui4 | clasp-ui4절 그림 위치/효과 차이. **`applyBulk`/`bulkPlan`/Q2 무변경**, 선택 적용 각 탭. | progress 사유. 동작 무변경. |

(관찰, 문제 아님) `GeneralSettingsView` 기존 "키 편집으로 돌아가기"=`closeGeneral`, `DeviceChooserView`/`GeneralSettingsView` 프레임 조정만, `screen` `windowClosed`/`deviceSwitched` 리셋, `selectedTab` 보존. `MatchBarStatus`는 오타 추정(사실은 `MenuBarStatus`).

## 설계와 다른 구현 + 이유
- 위 경미. `screen`/`effectiveScreen`/`selectScreen` + `SettingsScreen` + `KeyDetailTab` 추가(기존 `showsDeviceChooser`/`showsGeneral`/`deviceChooserRequested`/`generalRequested` 대체, 동작 보존). 
- 설계 v0.24/0.25 + clasp-ui의 D14·D15·D12는 **P7g/P7h/L4**; P7s "화면 구조만"으로 미구현. 
- 멀티 선택 적용 배치 유지(동작 무변경). 

## 설계와 다른 점(설계 변경·[미확인])
- 없음(P7s 범위; 추가 `[미확인]` 도입 안 함). `MatchBarStatus`는 요구 문구 부재(코드 `MenuBarStatus`). 

## 못 한 것
GUI 수동(시각·시트·alt+tab·권한·②③·키찾기 표시·Q1/Q2·멀티·장치·앱플러그인·일반), 실기기·권한·OSLog 스트림, `xcode-tools` MCP 미사용(CLI), 추론 vs 확인 분리. verifier 무수정. 소스·파일 수정 안 함. (알려진 verifier 자가보고: 기준선 확인 중 임시 `git stash`+`git checkout`+`stash pop`+`git add` 후 즉시 복원 + 상태 재확인; 최종 소스/문서 무변경, main, no stash, P7s 7 staged, 사용자 docs 보존. 오케스트레이터 재확인.)
