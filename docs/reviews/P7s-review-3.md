# P7s 검증 보고 3 (다시 진행, Claude Code)

- 대상: d0b1394..f3c9fa4 (`[P7s] 설정 창 구조: 사이드바 + 키 상세 동작/LED 탭(화면 구조만)`)
- 배경: 인계 뒤 사용자 결정으로 로컬 LLM의 P7s·P7g 코드를 되돌리고(bfe201c) P7s를 처음부터 다시 했다. P7s-review-1·2는 로컬 LLM 시도의 기록이다
- 판정: **통과**

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | clean build 성공, Swift 경고 없음. 테스트 235개 통과, 실패 0. Release 구성 빌드 성공 |
| 범위 (화면 구조만) | 확인 | 바뀐 코드는 UI 파일, 새 순수 상태 `SettingsNavigation`, `KeyEdit.actionUnspecified`(Q1 주황 점용 계산 하나)뿐이다. Coordinator·LEDSynchronizer·BindingStore·SettingsDraft·ClaspDevice는 바뀌지 않았다. LED 효과(D14), 앱 열기(D15), 앱 플러그인(D12)은 넣지 않았다 |
| 사이드바 (8.2) | 확인 | 키 배치(기본) / 장치 / 앱 플러그인 / 일반. 아래에 장치·입력 차단 상태 줄이 있고 메뉴바와 같은 `MenuBarStatus`를 쓴다. 권한이 없으면 경고와 "시스템 설정 열기"가 나온다. 키 배치 아이콘은 사용자 결정대로 `square.grid.3x2`이고, 네 아이콘이 모두 이 시스템에 있음을 테스트(`sidebarSymbolsExist`)로 확인한다 |
| 첫 실행 (D11) | 확인 | 선택된 장치가 없으면 어떤 항목을 골라도 장치 화면이 먼저 나온다(`visible(hasActiveDevice:)`, 테스트 있음) |
| 키 상세 머리·탭·공통 | 확인 | 머리(키 번호, 행·열, 상태, 키 이름)는 탭 밖에 있다. 동작 탭(대상 앱, 동작 종류·편집, ①, ②)에는 동작 미지정이면 주황 점(Q1)이 붙는다. LED 탭은 색·HEX·③만 있다. 바인딩 삭제는 탭 밖에 있다 |
| 탭·draft 유지 (8.2, Q4) | 확인 | 탭과 화면 상태는 draft와 분리된 값이다. `draftSurvivesSidebarRoundTrip`이 키 이름과 색을 바꾼 뒤 사이드바·탭을 왕복해도 draft 값 자체가 같은지 본다(이전 시도의 약한 테스트를 대체). 마지막 탭은 다른 키를 골라도 유지된다 |
| 여러 키 (D8) | 확인 | 같은 두 탭. 동작 탭에는 대상 앱, LED 탭에는 색. 적용 로직(`applyBulk`)과 Q2 확인은 그대로다 |
| 창 크기 | 확인 | 최소 폭 1172(사이드바 190 + 1 + 격자 600 + 1 + 상세 380)를 상수 한 곳에서 계산한다. 사이드바는 고정 폭이다. P7a의 contentSize와 최소 높이를 유지한다. implementer 실행 확인(AX 좌표): 최소 크기 1172×734에서 사이드바 4항목과 취소·저장 버튼이 창 안에 있다 |
| D2 | 확인 | 대상 앱 활성화는 TrialRunner 한 곳뿐이다. 나머지 `NSApp.activate()`는 Clasp 자신의 창이다 |
| config.json | 확인 | implementer가 작업 중 만든 백업과 같다(크기 5091, `ledEffect` 10건 보존). 보고에 적힌 해시 값은 실제 값(a7fae51f…)과 달라 잘못 옮겨 적은 것으로 보인다 |

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미 | Clasp/UI/BulkEditorView.swift | 화면 설계 4절 | "선택한 키에 적용"이 설계 그림처럼 LED 탭 안이 아니라 탭 밖 하단에 있다. 대상 앱(동작 탭)과 색(LED 탭)을 함께 적용하므로 이렇게 했다 | 사용자 확인에서 불편하면 바꾼다 |
| 경미 | Clasp/UI/SettingsView.swift | 화면 설계 | 저장 영역이 우측 열 아래가 아니라 내용 영역 전체 폭 하단에 있다(P7a 배치 유지). 동작은 같다 | 그대로 둔다 |
| 경미 | Clasp/Domain/KeypadInputModel.swift | 인계 점검 1 | P7f 시험 상태 변수 `ledTest*`가 `#if DEBUG` 밖에 있다(이번 범위 아님) | P7g에서 정리한다 |
