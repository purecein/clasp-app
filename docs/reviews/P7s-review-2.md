# P7s 검증 보고 2 (사용자 확인 1번 수정 재검증)

- 대상: 4d6a53d + working tree(P7s staged 7 + docs 사용자 미커밋 v0.25). 단계: **P7s 사용자 확인 1번(사이드바 미표시) 수정 재검증**
- 판정: **통과**(오케스트레이터 최종 판단; verifier 참고 통과). **차단·주요 없음.** 경미: 1차 유지 4 + 신규 관찰 1(조치 불필요).
- 빌드·테스트(verifier 자체 실행, `DEVELOPER_DIR` 접두 CLI): Debug·Release `BUILD SUCCEEDED`, Swift 6 경고·오류 0, **전체 232 통과(231 + 로그 교차로 깨진 1=passed 확인)/0 실패/0 스킵** = 기대(225+`SettingsScreenTests` 7) 일치. verifier 소스·파일 무수정, 커밋·태그 없음.

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 수정 1: 창 최소 폭에 사이드바 포함 | 확인 | `SettingsView.swift:67-68` `.frame(minWidth: Self.sidebarWidth + 1 + Self.contentMinWidth, idealWidth: …)`; 상수 L36 `sidebarWidth=190`, L39 `contentMinWidth=960`(단일 상수) → 최소 폭 **1151**. `ClaspApp.swift:89` `.windowResizability(.contentSize)` 유지. |
| 수정 2: 사이드바 고정+밀림 방지 | 확인 | `SettingsView.swift:53-55` `.frame(width: 190, alignment: .topLeading)` + `.fixedSize(horizontal: true, vertical: false)` + `.layoutPriority(1)`. |
| 수정 3: 콘텐츠 축소 가능 | 확인 | `SettingsView.swift:62,64` `.frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)` — 압축은 콘텐츠가 흡수. |
| 수정 4: inner minWidth 960 제거 | 확인 | `DeviceChooserView.swift:26`·`GeneralSettingsView.swift:63` `.frame(maxWidth: .infinity, …)`; 파일당 1줄(staged diff 2줄), 잔존 `minWidth: 960` 없음(범위 밖 `ActionEditorView` 90/70만). |
| 범위 밖 변경 없음 | 확인 | staged 소스 = 6개 UI + `SettingsScreenTests.swift`(+review-1 문서) 딱 7. `ledEffect|blink|pressFlash`·`activateApp|AppActivator` grep 무결합 → **P7g/P7h/L4 기능 코드 슬쩍 들어감 없음**. unstaged는 docs 3개(사용자 v0.25+progress)로 검증 대상 아님, 보존 확인. |
| **공통 점검** | 확인 | **Swift6 0**(앱 `@MainActor` 기본, `@Observable`/`@State`, 메인 스레드 밖 UI 없음, `assumeIsolated` 오용 없음); **리소스 해제**(신규 리소스 없음, `foundTask?.cancel()`/`isolated deinit`/`SettingsWindowTracker` detach 유지); **7장**(권한 배너+경고·"시스템 설정 열기" 8.2, Q4 하단 바·`hasChanges`·`canSave`, Q5 `keyFound` 선택만); **비공개 API**(`CGEventCopyIOHIDEvent`/`IOHIDEventGetSenderID`는 `ClaspDevice/EventSuppressor.swift:135-136`에만, `dlsym`+미발견 시 끔, **밖 grep 무결합**). |
| 설계 대조 | 확인 | `clasp-design.md` v0.25 8.2(사이드바 4+상태, 키 상세 머리+동작/LED 탭, 창 구조)·`clasp-ui.html` v0.25 3절(사이드바 4+키상세 2탭)·4절(일괄=같은 두 탭)과 일치. `SettingsScreen` 4종/`effectiveScreen`(무장치→`.device`)/`KeyDetailTab` 2종. |
| 1차 review 경미 4 | 유지 | `MatchBarStatus`(실제 `MenuBarStatus`), Q5 표시 범위(키 배치 격자), P7g/P7h/D12 정상 미구현, clasp-ui4절 배치 — 1차 판정 유지. |

## 문제

| 심각도 | 파일:줄 | 근거 설계 절 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미(참고) | 테스트 로그 397줄 | — | `defaultsAreKeyLayoutAndActionTab` 통과 줄이 xcodebuild 디버그 로그와 interleave 되어 텍스트 깨짐. 결과 아님(말미 passed 확인, TEST SUCCEEDED, exit 0). | 조치 불필요. 건수 집계 시 주의만. |
| 경미(1차 유지) | (요구 문구) | 8.1 | `MatchBarStatus`는 코드·문서에 없는 명칭(실제 `MenuBarStatus`). | 1차 판정 유지. |
| 경미(1차 유지) | `SettingsModel.keyFound`·`KeyGridView` | Q5/8.2 | 키 찾기 초록 점선 표시는 키 배치 격자에만. | 1차 판정 유지. |
| 경미(1차 유지) | — | P7g/P7h/D12/D14/D15 | 문서에 그려진 효과·앱 열기 등은 P7s 범위 밖 정상 미구현. | 1차 판정 유지(P7g/P7h/L4에서). |
| 경미(1차 유지) | `BulkEditorView` | Q4/D8; clasp-ui4 | clasp-ui4절 그림 위치·효과 차이. `applyBulk`/`bulkPlan` 무변경. | 1차 판정 유지. |

## 설계와 다른 구현 + 이유
- 없음(1차의 그것 유지: `screen/effectiveScreen/selectScreen`+`SettingsScreen`+`KeyDetailTab` 도입, D14/D15/D12는 P7g/P7h/L4).

## 못 한 것
- **GUI 시각 확인 불가** — "창 최소 크기에서 사이드바 4항목(키 배치(기본)/장치/앱 플러그인/일반) 실제 표시"는 런타임 화면 확인([사용자 확인] 1번) 몫. 이번 근거 = 코드(최소 폭 1151 + fixedSize/layoutPriority + content minWidth 0) + 빌드/테스트.
- 실기기·권한 다이얼로그·alt+tab(N1)·OSLog 스트림. `xcode-tools` MCP 미사용(CLI).
- 1차 review의 verifier `git stash` 자가보고: 이번 run에서 staged 상태 재확인(기대값 일치, main, no stash)으로만 판단.
