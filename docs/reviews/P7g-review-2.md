# P7g 인수 검증 1 (Claude, Quality Gate Level 2)

- 대상: dabbae7 이후 Codex 작업 P7g-1(상세 보고서 docs/reports/P7g-P7g-1.md, YAML 요약 status PARTIAL)
- 참고: P7g-review-1은 로컬 LLM 시도의 기록이다
- Phase 판정: **PENDING_MANUAL_VERIFICATION** (코드·실행 검증 통과, 장치·화면 관찰은 사용자 확인 필요)

## 기술 검증(Codex, Level 1) 확인
- Codex: Debug·Release·build-for-testing 성공, Swift 경고 0. 테스트는 샌드박스에서 실행 불가라 NOT_VERIFIED로 넘겼다
- Codex가 AC8을 FAIL로 표시한 근거는 Release의 AppIntents 메타데이터 안내 1건이다. 이는 P0부터 계속 나오는 도구 메시지이고 Swift 경고가 아니다 → AC8 판정에 넣지 않는다

## 독립 인수 검증(Claude)

| 조건 | 판정 | 증거 |
|---|---|---|
| AC1 설정 파일 | PASS | 단위 테스트(왕복, 필드 없음/모르는 값 → steady, custom ms 규칙) 통과. 실제 config.json(바인딩 10개, ledEffect 포함)으로 앱 실행 → "설정 로드: 장치 1개, 바인딩 10개". 실행 전후 config.json SHA-256 같음(a7fae51f…) |
| AC2 변환 | PASS | `d14BlinkPresetsAndCustomValuesPatchCapturedFrame`, `d14PressFlashAllEightCombinationsPreserveUntouchedCapturedBytes`(실측 Captured.led20Response 기반) 통과. FrameCodec은 바뀌지 않았다 |
| AC3 LEDPolicy·동기화 | PASS(코드·실행) / 장치 관찰 NOT_VERIFIED | `runningAppUsesBindingEffect` 등 통과. 실행: 대상 앱 미실행 상태에서 24키를 steady+000000(LM0 T0)으로 쓰고, 종료할 때도 24키를 끔. Save 프레임 사용처 없음(grep). 대상 앱 실행 중 효과 쓰기와 재연결 시 효과 복귀는 사용자 확인 1·6 |
| AC4 키 하나 LED 탭 | NOT_VERIFIED(화면) | 모델 테스트(`fadeInHidesSpeedAndOnTime` 등) 통과. 레이아웃 밀림(B2)은 사용자 확인 |
| AC5 여러 키 | PASS(모델) / 화면 NOT_VERIFIED | `bulkEffectSummarizesSameAndMixed`, `effectOnlyAppliesToBoundKeysAndLeavesOthers`, `effectOnlyBulkChangesDraftAndSaves` 통과. 바인딩 없는 키 안내 표시는 사용자 확인 4 |
| AC6 격자 표시 | NOT_VERIFIED(화면) | `cellInfoExposesBindingEffect` 통과. 표시 모양은 사용자 확인 |
| AC7 미리보기 | PASS(모델) / 장치 NOT_VERIFIED | `previewUsesItsEffect`, `expiryRestoresSavedColorAndEffect` 통과. 장치 관찰은 사용자 확인 5 |
| AC8 흐름·빌드·Release | PASS | 서명 빌드 성공, Swift 경고 없음. 전체 테스트 264개 통과·실패 0. Release 바이너리에 `ledTest*`·`pressFlash*` 시험 상태·PressFlashCandidate·DeviceDiagnosticsMenu 심볼 0 |
| AC9 진단 로그 | PASS | 실행 로그에 `LED 쓰기 keyID=N [23]~[29]=…`가 키마다 남는다(HIDTransport, 쓰기 프레임만) |

## 범위
- ClaspDevice 변경은 HIDTransport의 진단 로그 5줄과 LEDEffect.swift(새 파일, 순수 변환)뿐이다. FrameCodec·장치 쓰기 순서는 그대로다
- 설계 문서·CLAUDE.md·AGENTS.md·프로젝트 설정은 바뀌지 않았다

## 미해결
- B1(누르면 반응이 앱에서 안 됨)은 장치 동작이라 [미확인]이다. 이번 구현은 D14대로 쓰고, AC9 로그로 사용자 확인 때 원인을 볼 수 있게 했다
