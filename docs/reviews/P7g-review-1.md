# P7g 검증 보고 1 (LED 효과 설정, D14)

- 대상: `d702d10`(P7s-pass) + working tree(미커밋). 단계: **P7g 전체 3개 구현 런** — 1(domain/device: `LEDEffect`·스키마·정책·미리보기 API) + 2a(키 편집 UI·격자·모델) + 2b(일괄 지정 UI·모델).
- 판정: **통과**(오케스트레이터 최종 판단; verifier 참고 통과). **차단·주요 0건.** 경미(참고) 2건(조치 불필요).
- 빌드·테스트(verifier 자체 실행, `DEVELOPER_DIR` 접두 CLI): Debug `build` 성공 + **`test` 266 통과/0 실패/0 스킵**(249 + run 1 신규 17 + 2a 12 + 2b 6 — implementer 보고와 정확히 일치), Release `build` 성공, Swift 6 코드 경고·오류 0. verifier 소스·파일 무수정, 커밋·태그 없음.

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| [검증]1 6.1 스키마↔모델, 기존 설정 열림 | 확인 | `BindingStore` ledEffect parse/serialize 실독 — 부재→steady(ledEffect 없는 기존 config 그대로 열림), 손상→steady+issues, onMs/offMs는 custom일 때만 직렬화. `schemaVersion` 1 유지. `BindingStoreTests` + `LEDEffectEditTests`(ledEffect 없는 config 예시→steady) 커버. |
| [검증]2 D14 표값 변환 | 확인 | `ClaspDevice/LEDEffect.swift` 실독 — 프리셋 25/50/100, `ticks(ms:)=round(ms/8)` 클램프 1–255, custom 무ms→50, Light Mode 9/3/15/14, 트리거 1/3, blink=8+T0, fade는 onTime nil([25] 미변경, F17) 전부 D14 표와 일치. `LEDEffectTests` 9개 실행 확인. 지어낸 캡처 바이트 없음(설계 표 기재 사실 기반). |
| [검증]3 재쓰기·바이트 보존·Save 없음 | 확인 | `LEDSynchronizer` 바뀐 키만 `setLED(color:effect:)`(색+효과 비교), 일시정지·종료 24키 `.off`. `SayoDevice6x4F.setLED` 읽기→패치→체크섬→쓰기→에코(1회 재시도), **Save 없음(D4)**, 대상 외 바이트 유지(F6). 재접속 시 24키 전체 재쓰기(6.4). |
| [검증]4 일괄 범위(D8, D9) | 확인 | `BulkInput(app,color,effect)` — 동작·키 이름 없음. BulkEditorView 동작 탭=앱만, LED 탭=색+효과. "여러 값" 요약(`bulkEffect(forKeys:)` BulkValue), `q2ClearStillWorksWhenEffectChangesToo`(Q2 공존) 테스트 통과. |
| [검증]5 미리보기 효과 | 확인 | `startLEDPreview(effect: nil 기본)`이라 P7e 기존 호출자 영향 없음. `previewSingle/previewBulk` 효과 전달, 시작/만료/취소 시 목표 상태로 복귀(상태기계 실독), `previewUsesItsEffect` 통과. |
| 공통 1 범위 밖 변경 | 확인 | `git status` 17 수정(소스 12+테스트 5)+untracked 2 전부 P7g 대상. docs 3(design/ui=사용자 v0.25, progress=오케스트레이터)는 지정 제외. |
| 공통 2 편차 기록 | 확인 | 알려진 편차 2건만: (a) 2a fadeIn/fadeOut 저장 `custom`→로드 `.normal` 정규화(UI 비노출 부합), (b) 2b 일괄 효과 "초기값과 다르면 적용"(nil=불변 패턴). 모두 progress.md P7g절에 기록, 코드와 일치. |
| 공통 3 Swift 6 | 확인 | Debug·Release 코드 경고·오류 0, 신규 `#if DEBUG` 0. |
| 공통 4 리소스 해제 | 확인 | 미리보기 타이머 cancel/drop 정리 실독(신규 리소스 회귀 없음). |
| 공통 5 7장 오류 처리 | 확인 | 미리보기 불가 메시지(미연결/일시정지 Q3) 존재, 에코 실패 경고는 P7f 기존 경로. |
| 공통 6 비공개 API | 확인 | `CGEventCopyIOHIDEvent`·`IOHIDEventGetSenderID`·`dlsym`은 `EventSuppressor.swift`에만(전체 grep). |

## 문제

| 심각도 | 파일:줄 | 근거 설계 절 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미(참고) | 테스트 로그 | — | verifier 초기 집계 267은 재계산 오류(266 확인, 249+12+6). 결과 아님. | 조치 불필요. |
| 경미(참고) | Release 빌드 | — | `appintentsmetadataprocessor` 경고 1건은 인프라 산출(프로젝트에 AppIntents 없음), 이번 변경과 무관. | 조치 불필요. |

## 설계와 다른 구현 + 이유
- (a) 2a: fadeIn·fadeOut의 저장된 `speed: custom`(수동 편집 config 경로)은 로드 시 `.normal`으로 정규화 — 속도가 UI에 노출되지 않으므로, `KeyEdit` 재적용으로 draft가 무조건 "변경"으로 보이는 것을 방지. 설계 미명시 경로, 비노출 결정에 부합.
- (b) 2b: 일괄 효과 편집 상태는 "초기값과 다르면 적용" — D8 "여러 값이면 기본값, 사용자가 직접 고르면 그 값이 적용 대상"과 app/color의 nil=불변 패턴을 동시에 만족시키는 최소 해석.

## 못 한 것
- **실기기 LED 효과 실측 불가** — 8ms 단위, [23] 상위 비트, [25]가 Blink/Breathing Once 반응 속도에 영향을 주는지(진행 기록 [미확인] 3건)는 표대로 구현 확인만. **사용자 확인 2·3번에서 실측 대기.**
- Release **테스트** 실행 불가 — 기존 프로젝트 구성(`ENABLE_TESTABILITY` Debug-only + `@testable import`; pbxproj 미변경). P7f와 동일 기준.
- GUI 시각 확인(세그먼트 픽커, 격자 칸 우하단 효과 이름, "여러 값" 표시)은 코드+테스트로만 — 실제 화면 미구동. **사용자 확인 몫.**
- OSLog 스트림 별도 수집 없음(로그 문구는 코드 실독).
