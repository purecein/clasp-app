# P7h 인수 검증 1 — 앱 열기 동작 (D15)

- 판정: PENDING_MANUAL_VERIFICATION (자동 검증 통과, 장치·화면 관찰 남음)
- 대상: c0985fa 위 작업 트리 (Codex P7h-1, status PARTIAL = 수동 확인 대기, 보고서 docs/reports/P7h-P7h-1.md)

| 인수 조건 | 상태 | 근거 |
|---|---|---|
| AC1 AppActivator | NOT_VERIFIED | Domain/AppActivator.swift 신설: 숨김 해제 → yieldActivation + activate(P7e 방식) → 최전면 확인, 이후 NSWorkspace.openApplication. 방식은 action 로그. 실제 동작은 사용자 확인 2~4 |
| AC2 활성화 코드 한 곳 | PASS(정적) / ② 회귀 NOT_VERIFIED | grep: 대상 앱 활성화(unhide·yieldActivation·activate·openApplication)는 AppActivator.swift뿐. 나머지 NSApp.activate()는 Clasp 자기 창(ClaspApp·SettingsModel·MenuBarContent), NSWorkspace.shared.open은 시스템 설정 URL(기존). ② 동작은 사용자 확인 7 |
| AC3 activateApp 저장 | PASS | BindingStoreTests 왕복·기존 설정 읽기 테스트 통과 |
| AC4 D2 건너뛰기 범위 | PASS(단위) | PressDecisionTests: activateApp만 우회, Q3·Q5는 막음. 실제는 사용자 확인 5·6 |
| AC5 키 누름 표시 | NOT_VERIFIED | 문구·화면 선택 구현. 포커스·다중 화면은 사용자 확인 |
| AC6 설정 창 | NOT_VERIFIED | 종류 전환 테스트 통과. 화면은 사용자 확인 1·7 |
| AC7 테스트·경고·범위 | PASS | Claude 실행 xcodebuild test: 272 통과, 0 실패, Swift 경고·오류 0. 변경 파일은 Clasp/·ClaspTests/와 보고서뿐 |

## 문제
- 경미(Codex 리뷰 medium): NSWorkspace 열기 요청은 제출 뒤 시간 제한이 지나거나 일시 정지·설정 창 열림으로 바뀐 뒤에 완료될 수 있다. 누름은 그 전에 받아들여진 것이라 Q3·Q5 위반은 아님. 기록만
- 경미: 같은 Bundle ID 여러 인스턴스 중 Clasp 시작 전 활성화 이력이 없으면 PID 순. 최소화 복원은 대상 앱의 다시 열기 처리에 의존 → 사용자 확인 3
