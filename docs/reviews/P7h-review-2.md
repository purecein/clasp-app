# P7h 인수 검증 2 — P7h-2 앱 열기 키 LED (설계 v0.27)

- 판정: PENDING_MANUAL_VERIFICATION (자동 검증 통과, 장치·화면 관찰 남음)
- 대상: a176d04 위 작업 트리 (Codex P7h-2, 보고서 docs/reports/P7h-P7h-2.md)

| 인수 조건 | 상태 | 근거 |
|---|---|---|
| AC-L1 | PASS(단위) / 장치 NOT_VERIFIED | LEDPolicyTests 앱 열기 키 = 색 + steady, 실행 여부 무관, 미설치 끔 |
| AC-L2 | PASS(단위) / 장치 NOT_VERIFIED | 실행 변경 갱신 범위에서 앱 열기 키 제외 테스트 |
| AC-L3 | PASS(단위) | 저장 효과 보존·동작 전환 후 복원 테스트 |
| AC-L4 | NOT_VERIFIED | 효과 선택 비활성·안내·격자 점등·일괄 효과 제외 구현. 화면은 사용자 확인 |
| AC-L5 | PASS | Claude 실행 xcodebuild test: 276 통과, 0 실패, Swift 경고 0. 테스트 변경: 함수 이름 변경(keys(boundTo:) → keysAffectedByRunningChange, 조건 동일), 격자 기대값 1건(앱 열기 키 ledOn false → true, v0.27 근거) |

## 문제
- 경미(Codex known_issues): 미리보기 중 동작을 바꾸면 미리보기 타이머가 끝날 때까지 유지(설계에 정의 없음). 실행 중인 앱은 설치된 것으로 봄(기존 규칙). 기록만
