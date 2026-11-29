# P7g 인수 검증 3 — P7g-2 "누를 때 바로" 수정 (설계 v0.26)

- 판정: PENDING_MANUAL_VERIFICATION (자동 검증 통과, 장치 관찰 남음)
- 대상: 4a43099 위 작업 트리 (Codex P7g-2, 보고서 docs/reports/P7g-P7g-2.md)

| 인수 조건 | 상태 | 근거 |
|---|---|---|
| AC-F1 | PASS | LEDEffect.swift: pressLightUp → 4, pressFadeIn → 3. 다른 바이트 처리 변경 없음 (변경 메타데이터 확인) |
| AC-F2 | PASS | rawValue(저장 이름) 변경 없음. 바뀐 것은 장치 값 하나 |
| AC-F3 | NOT_VERIFIED | 문구 추가 확인(LEDEffectEditorView). 화면 표시는 사용자 확인 |
| AC-F4 | PASS | Claude 실행 xcodebuild test: 264 통과, 0 실패, Swift 경고 0. 테스트 기대값 변경은 CapturedFrameTests의 바로 1→4 한 곳 |
| AC-F5 | PASS | 변경 파일 3개 + 보고서. 개발 메뉴 후보 시험 그대로 |

## 문제
- 경미: LEDEffectEditorView 세부 영역 높이 150→200pt(설명 줄 공간). B2(효과 전환 시 밀림)와 관련 → 사용자 확인
- 경미: 한 번 깜박 외 모양의 설명 "반응 전후 상태는 ‘한 번 깜박’에서 확인했습니다"는 다른 모양이 [미확인]이라는 뜻이 약하다. 고치지 않음(기록)

## 추가 (P7g-3 문구 수정 후)
- 설계·시안 문구 바로잡음(1e8930f), 화면 문구 Codex 수정(LEDEffectEditorView 한 줄). Claude 실행 테스트 264 통과, 0 실패, Swift 경고 0
- 사용자 확인: 바로·서서히 장치 동작 표와 일치, 화면(문구·밀림) 정상, 속도 변경 확인. AC-F3 PASS
- 로그 [24] 바이트 관찰: 사용자가 생략하기로 함 → NOT_VERIFIED(사용자 예외 승인). [24]=4/3은 자동 테스트로 확인
- 판정: PASS (예외 1건: 로그 바이트 관찰 생략)
