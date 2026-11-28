# P7f 검증 보고 1

- 대상: 47eef64 + working tree(P7f 미커밋 변경). 단계: **P7f LED 효과 장치 확인(관문)**
- 판정: **통과** (오케스트레이터 최종 판단. verifier 참고 통과.) **차단·주요 없음.** 경미 5.
- 빌드·테스트: Debug·Release `BUILD SUCCEEDED`, Swift 6 경고·오류 0, `XcodeRefreshCodeIssuesInFile` 0, **전체 225 통과/0 실패**(기존 209 + 신규 16). 테스트 위조·수정-통과 없음. verifier는 소스·파일 무수정.

## 확인한 것 (설계 대조)

| 항목 | 결과 | 근거 |
|---|---|---|
| F17 효과 필드 읽기·패치 | 확인 | `FrameCodec.ledEffect`, `patchLEDAndEffect`. [23] 하위4 LM/상위4 보존, [24] Trigger, [25][26] nil 보존/값 변경, RGB [27~29], 대상 외 불변, F5 체크섬, 섹션 0x11. `FrameIndex` 23/24/25/26. 실측 프레임 + 대상 바이트 변형만(F17 `[조사]` 표로 프레임 생성 안 함). |
| steady / blink / 끔 (D14·F17·D5·6.3) | 확인 | steady LM0/Trigger0; blink LM8/Trigger0 + `blinkOnTime=100`+`blinkOffTime=100`(8ms→800ms; `0x64 0x64`); **끔=steady+000000**; `LEDState.off`; `setAllLEDsOff`; 종료·일시정지·전환 24키; app `LEDPolicy` 끔=`RGB.off`+`.steady`. |
| ledState (색,효과) + 비교 (6.2·6.3·P7f) | 확인 | `ledState: [Int: LEDState]`; `LEDPolicy.changedKeys` 색+효과; steady 목표 vs 현재 효과 차이→변경; 바뀐키만/강제24/무효화; 연결 시 읽은 값 안 넣음; `ledFrames` 보존. |
| 쓰기 원칙 (6.6·D4·F6·F5) | 확인 | `setLED(color,effect)` read→`patchLEDAndEffect`→checksum→write→echo(1회 재시도) 한 `channel.serial`; **Save 없음**; `setLED(keyID:color:)→steady`; 실패 무효화; `readLEDFrame` 읽기만; `patchLED` 하위호환; reportID 제외[0]/63B/0x21/0x12/0x3c/섹션/300ms. |
| 설정/P7g·P7h 침범 없음 (P7f) | 확인 | `LEDPolicy`/`LEDBinding` 효과 미연결; `config.json` `ledEffect` 미추가; 모든 바인딩 steady; `LEDEffect` `.steady`만; `schemaVersion` 1; **pressFlash 미채택**; `activateApp`/`AppActivator`(D15/P7h) 미구현. |
| pressFlash 후보 (D14 P7f) | 확인 | `PressFlashCandidate.all` 8(LM9/3/15/14 × Trigger1/3, LM 바깥·Trigger 안쪽, number1~8); 현재 번호; "다음 후보" 순환; **현재 켜진 색 유지**(ledState→stored→readLEDFrame; 확인 불가 시 쓰기 안 함); 속도·on/off 보존; Save 없음; 에코. |
| 진단 메뉴 DEBUG-only | 확인 | `DeviceDiagnosticsMenu #if DEBUG` + 호출 `#if DEBUG`; "LED 프레임 읽기"([23]~[29]+63B→led 로그), "LED 효과 시험"(Key ID·색·F17 LM·Trigger0~8·on/off·Save 없음·목표 복구+`requestLEDResync`), "pressFlash 후보 순서대로 쓰기". Release 빌드 메뉴/심볼 없음; Debug 존재. F17 표 값 일치. |
| 테스트 데이터 실측만 | 확인 | 사전 확인 문서·`hidprobe2 seal()`·`docs/reference/captures` 실측 + 대상 바이트 변형; 대상 외 불변 확인. `PressFlashCandidateTests`는 F17 이름·값만. |
| **[먼저] CLAUDE.md** | 사용자 결정 | 설계 v0.23 확인(→진행). [먼저] CLAUDE.md 수정(D1~D15/D2)+커밋은 **"CLAUDE.md는 수정하지마"**로 취소. CLAUDE.md 미변경. |
| **공통 점검** | 확인 | 범위 밖 변경 없음(P7f); 설계와 다른 구현+이유 기록; **Swift 6 경고·오류 0**; **메인 스레드 밖 UI 접근 없음**; 콜백·런루프·IOKit 해제 유지; **7장 오류 처리**(notReady·invalidKeyID·에코 재시도+writeWarning+echoMissing·invalidResponse·transport·끔 실패·동기화 재시도·readLED 검증); **비공개 API `EventSuppressor` 밖 없음**. |

## 문제

| 심각도 | 파일:줄 | 근거 설계 절 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 경미 | `Clasp/Domain/KeypadInputModel.swift` | P7f [검증] DEBUG-only | P7f 멤버·메서드 주석 "(#if DEBUG)"지만 실제 `#if DEBUG`는 메뉴 생성·호출에만. 요구(메뉴 DEBUG-only + Release 미포함)는 만족(Release 문자열/심볼 확인). | 주석 정정 또는 엄격 `#if DEBUG`. (선택.) |
| 경미 | `Clasp/Domain/LEDPolicy.swift` `changedKeys` 주석 | P7f/P7g; 6.3 | "P7f 아직 효과 연결 없음" + `P7f` 표기. 목표=색+`.steady`, 비교=색+효과, **효과 설정 연결은 P7g**. 기능 위반 아님. | 문구 정정. (선택.) |
| 경미 | `ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift` `setLED` | 6.6; P7f | 무효화는 echo 실패에서. read/patch 실패는 쓰기 전이라 손상 없음. 요구 문구상 문자차. | 문자 충족 시 `serial` 실패도 무효화. (오케스트레이터 확인; 현행 유지 가능.) |
| 경미 / [미확인] | `ClaspDevice/KeypadDevice.swift` `DeviceLEDEffect.blink*` | D14; F17 `[미확인]`→P7f | `blinkOnTime/OffTime=100`. 8ms→800ms, `0x64` 측정 근거. **실기기 깜박임·속도·보기 좋은 값 미검증.** `.blink` 미연결(P7g). | 실기기 `LED 효과 시험` 후 값 재검토. |
| 경미 / [미확인] | `PressFlashCandidate`; D14 `pressFlash` | D14 `[미확인]`; F17 | 8개 조합·코드 정합 확인. **실제 장치 동작·채택 조합 미검증.** `pressFlash` 미채택(P7g). | 실기기 8개 순회 확인. |

## 설계와 다른 구현 + 이유
- `DeviceLEDEffect.steady [25][26] nil`(물리 보존) + `.steady` 비교. steady=LM0/Trigger0, 끔=steady+000000, 목표=색+`.steady`. (F17/D5/6.3.)
- steady는 `[24]=0`이라 `[24]=1` 실측 캡처 쓰기 프레임과 byte-identical 아님(설계 P7f: engine이 trigger 직접 쓴다). 대상 외 불변+체크섬으로 검증.
- `pressFlash .off` 폴백(켜진 색 덮어쓰기) P7f 범위 내 안전 수정.
- `CLAUDE.md` 미수정(사용자). 알려진 설계차(CLAUDE D1~D14 vs v0.23 D15/P7h 등)는 P7f 범위 밖.

## 범위 밖 (변경 안 함)
P7g ledEffect 설정/UI/일괄/미리보기/`pressFlash` 구현·채택, P7h D15 `activateApp`/`AppActivator`, D12. `LEDPolicy.target` 색만. `schemaVersion` 변화 없음. 커밋·태그 없음(orchestrator/사용자). CLAUDE.md·docs/clasp-design.md(사용자 v0.23)·`AGENTS.md`·`.opencode/` 미변경. verifier 소스·파일 무수정.

## 못 한 것
실기기(SayoDevice 6x4F)·GUI·OSLog 스트림·접근성 미실행. F17 실제 동작·pressFlash 채택·blink 타이밍·"누른 뒤 LED 안 꺼짐" 실기기 확인 → **사용자 확인(P7f 관문 docs/gates/P7f-result.md)**. 불확실은 `[미확인]`.
