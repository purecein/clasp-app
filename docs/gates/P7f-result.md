# P7f 관문 결과 — LED 효과 장치 확인

> **관문 단계.** 코드 검증은 통과(오케스트레이터 판정, docs/reviews/P7f-review-1.md; verifier 참고 통과; Swift6 경고0, 225 테스트). 이 문서는 **사용자가 실제 장치로 채운다.** P7f는 `[미확인]`(F17 실제 동작, D14 pressFlash 방식·깜박임 시간)을 **장치 확인**으로 닫는 단계다. 모르는 값은 "미확인"으로 두고 추측하지 않는다. Save는 하지 않는다(D4). 
>
> 절차: Clasp(Debug 빌드) 실행, SayoDevice 6x4F 연결, 해당 키 대상 앱 실행. 메뉴바 → **개발(DEBUG) → 장치 정보/LED 시험 → P7f 항목**. OSLog: `/usr/bin/log stream --predicate 'subsystem == "Clasp" AND category == "led"' --level info`. 
> - **"LED 프레임 읽기"** (이 키 / 24키 전부) → led 로그 `[23]~[29]`, 63바이트, 효과 파싱, 체크섬. 
> - **"LED 효과 시험"** → Key ID · 색(RRGGBB/팔레트) · Light Mode(F17 표) · Trigger(0~8) · 켜짐·꺼짐 시간(8ms). Save 없음. 시험 키는 **다음 동기화 때 목표로 복구**(또는 "재동기화"). 
> - **"pressFlash 후보 순서대로 쓰기"** → 고른 키에 8개 조합 하나씩, 현재 번호 표시, **"다음 후보"**. 평소/누르는 동안/뗀 뒤/몇 초 뒤 관찰. Save 없음. 

---

- 확인일: 
- 확인자: 
- 판정(통과 / 부분 / 실패): 
- 장치: SayoDevice 6x4F (VID 0x8089 / PID 0x0008 / FW / 시리얼 / 키 설정): 
- 빌드: Debug / Release, commit, 태그 여부: 
- 관련 코드 검증: docs/reviews/P7f-review-1.md. 

---

## (1) 연결 시 읽은 24키 [23]~[26] 값과 웹 도구 설정 비교

"LED 프레임 읽기 → 24키 전부" 후, 웹 도구에서 본 설정(Light Mode / Color Mode / 속도 / Trigger Event / 켜짐·꺼짐 시간 / 색)과 대조.

| Key ID | [23] | Light Mode [23]하위4 | [23]상위4(속도/Color Mode) | [24] Trigger | [25] on | [26] off | [27~29] RGB | 웹 도구 설정 | 일치 |
|---|---|---|---|---|---|---|---|---|---|
| 0 | | | | | | | | | |
| 1 | | | | | | | | | |
| 2 | | | | | | | | | |
| 3 | | | | | | | | | |
| … | | | | | | | | | |
| 20 | | | | | | | | | |
| … | | | | | | | | | |
| 23 | | | | | | | | | |

- 기본값 기대(참고, `[조사]`/실측): Light Mode **Static(0)**, **Color Mode Static Color**, Trigger **Press Light Up(1)**(장치 기본; 우리 장치 Key ID 20 실측 `[23]=00`,`[24]=01`,`[25][26]=64 64`), [23]상위 속도 보존. 불일치는 아래 비고.
- **대상 외 바이트 보존(F6)**: `LED 프레임 읽기` vs `LED 효과 시험` 전/후 비교. [23] 하위4만, [24], [25][26](지정 시), [27~29], 체크섬만 변경.
- **[23] 상위4(속도 2비트·Color Mode 등)**: 값/위치 `[미확인]`, 보존되는지 확인. 
- **체크섬 F5**: `체크섬일치=true`. 
- 비고 / `[미확인]`: 

---

## (2) steady로 쓴 키를 눌렀을 때 LED가 꺼지지 않는지

대상 앱 실행 + LED 켜진 키를 여러 번 누름. P7f steady(**Light Mode 0, Trigger 0**) 쓰기 + `ledState` 색+효과 비교로 **장치 저장 `Press Light Up`(trigger1) 잔존 원인** 제거 확인.

| 항목 | 결과 | 비고 |
|---|---|---|
| steady(LM0/Trigger0) 쓴 키 | | |
| 누르기 전 / 누르는 동안 / 뗀 뒤 / 1초 뒤 | | |
| **누른 뒤 꺼진 채 남지 않음** | | |
| 누를 때마다 재켜짐 불필요(Static) | | |
| 반복 누름 누적 문제 없음 | | |
| 끔 키는 steady+000000 | | |
| 비고 | | |

---

## (3) blink 동작 · 시간 값별 실제 속도 · 고른 값

"LED 효과 시험 → Light Mode **8 (Blink)**, Trigger 0". 켜짐·꺼짐 시간(8ms 단위)을 몇 가지로 바꿔 보기 좋은 속도 선택. **D14: 깜박임 속도 고정값 하나; 시간은 P7f에서 장치로 정함; [23]속도 상위 비트 보존.** 현재 코드 기본 `blinkOnTime=100`, `blinkOffTime=100`(=800ms/800ms; `0x64`).

| 켜짐 [25] | 꺼짐 [26] | (8ms 단위) 초 | 실제 속도 | 보기 좋음 | 비고 |
|---|---|---|---|---|---|
| 100 | 100 | 0.8 / 0.8 | | | 코드 기본 |
| 50 | 50 | 0.4 / 0.4 | | | |
| 25 | 25 | 0.2 / 0.2 | | | |
| 100 | 50 | 0.8 / 0.4 | | | |
|  |  | | | | |

- blink 동작 확인(켜짐·꺼짐 반복, LM8/Trigger0, 대상 외 보존): 
- **고른 값 `blinkOnTime` / `blinkOffTime`**: 
- (8ms 단위) 실측: 
- 비고 / `[미확인]`: 

---

## (4) pressFlash 후보 8개 결과 표

고른 키(켜진 상태). 각 조합 쓴 뒤 **평소(누르기 전) / 누르는 동안 / 뗀 뒤 / 몇 초 뒤(잔존 여부)**. 현재 켜짐 색 유지, [23]속도·[25][26] 보존, Save 없음. 대상 외 보존, 에코. `Light Mode`=F17 표, `Trigger`=F17 표. 현재 조합 번호 표시. 

| # | Light Mode | 값 | Trigger | 값 | 평소(누르기 전) | 누르는 동안 | 뗀 뒤 | 몇 초 뒤 | 결과 상태 유지 |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Blink Once | 9 | Press Light Up | 1 | | | | | |
| 2 | Blink Once | 9 | Press Fade In | 3 | | | | | |
| 3 | Breathing Once | 3 | Press Light Up | 1 | | | | | |
| 4 | Breathing Once | 3 | Press Fade In | 3 | | | | | |
| 5 | Fade In | 15 | Press Light Up | 1 | | | | | |
| 6 | Fade In | 15 | Press Fade In | 3 | | | | | |
| 7 | Fade out | 14 | Press Light Up | 1 | | | | | |
| 8 | Fade out | 14 | Press Fade In | 3 | | | | | |

- 현재 켜짐 색 유지 / RGB 덮어쓰기 안 함 확인: 
- "키를 누르기 전·누르는 동안·뗀 뒤·몇 초 뒤" 상세 메모: 
- 비고 / `[미확인]` / 에코: 

---

## (5) 조건에 맞는 조합 (pressFlash 장치 방식)

**조건 (D14): 평소 켜짐 → 누르면 반응 → 다시 켜짐.** 장치 자체가 하는 Light Mode + Trigger 조합이 있으면 장치 방식 우선, 없으면 Clasp 방식(효과 steady + 누름 시 끔→정해진 시간 뒤 목표로 재쓰기, D14 2안). 

- **조건에 맞는 조합 번호/명**: (위 (4) 표에서). 
- **없으면: "없음"** → Clasp 방식(P7g)으로. 
- **`pressFlash` 방식 결정 (D14)**: 장치 방식(번호/조합) / Clasp 방식 / (사용자가 P7g에서 확정): 
- **`pressFlash` 결과 상태 유지 여부**: 

---

## (참고) D14 합의 항목 (장치 확인 후 P7g)

- Light Mode 값표(F17): Static0, Indicator1, Breathing2, BreathingOnce3, Wave4, Switch6, SwitchOnce7, Blink8, BlinkOnce9, Fade out14, Fade In15. 
- Trigger(F17): None0, Press Light Up1, Release Light Up2, Press Fade In3, Release Fade In4, Press Next Color5, Release Next Color6, Script Running7, Script Stop8. 
- [23] 하위4 Light Mode / 상위 속도2 / Color Mode(위치 `[미확인]`, 보존) / [24] / [25][26] 8ms. 
- steady=Static0/Trigger0; 끔=steady+000000; blink=Blink8/Trigger0+시간; 속도 보존; Save 없음. 

---

## `[사용자 확인]` (단계 원문, 채움)

1. Clasp 실행 + "LED 프레임 읽기"로 24키 값을 led 로그로 남김. 웹 도구에서 본 설정(**Static / Press Light Up**)과 맞는지 **(1)** 에 적는다. 
2. 대상 앱을 실행해 LED가 켜진 키를 여러 번 누름. **누른 뒤 꺼진 채 남지 않는지 (2)** 에 적는다. 
3. "LED 효과 시험"으로 **Light Mode 8(Blink), Trigger 0**을 쓰고 시간 값을 몇 가지로 바꿔 보며 보기 좋은 속도를 **(3)** 에 적는다. 
4. "pressFlash 후보 순서대로 쓰기"로 **8개 조합**을 차례로 보고 **(4) 표**를 채운다. **누르기 전·누르는 동안·뗀 뒤·몇 초 뒤**를 적는다. 
5. 키패드를 **뽑았다 꽂아** LED가 원래 목표 상태로 돌아오는지 본다. **Save하지 않았으므로 시험 값이 남지 않아야 한다.** (위 (1)/(2) + 비고.)
6. **P7f-result.md를 Chat 대화방에 가져와 D14의 `pressFlash` 방식과 깜박임 시간을 정한다.** 고친 설계 문서(**v0.23+**)를 **docs/에 덮어쓴 뒤 P7g로 간다.** (P7f `P7f-pass` 태그·커밋·P7g 진행은 사용자 확인 후.)

---

## `[미확인]` 잔여 (추측 금지)
- F17 효과값 실제 장치 동작(전체 Light Mode/Trigger 표, `[23]`상위4·Color Mode 위치·속도 실제값, `[25][26]` 실제 타이밍). 
- `pressFlash` 채택 조합 / Clasp 방식 필요 여부. 
- `blinkOnTime`/`blinkOffTime` 최종 값(현재 100/100 임시; 측정 `0x64` 근거; P7f 장치로 정함). 
- "누른 뒤 LED 꺼진 채 안 남음" 실기기 확인(코드상 steady trigger0 + `ledState` 효과 비교로 원인 제거). 
- 재연결 시 시험값 안 남음(Save 안 함) 실기기 확인(5). 


---

## 사용자 확인 결과 (이번 확인)

- **"관문 다 확인했어."** 사용자가 관문 항목(1~5, (1)~(4) + 재연결 확인)을 확인 완료로 보고. 
- **추가 관찰**: "**Blink 상태에서 뽑았다꽂으면 Blink 되지 않는 것도.**" (Blink를 쓴 뒤 키패드를 뽑았다 꽂으면 그 키가 더 이상 깜박이지 않음.) → 아래 해석. 

### 해석 (설계 대조, 추측 아님)
1. **장치 하드웨어**: Blink(LM8/Trigger0)는 런타임 쓰기이고 **Save 하지 않는다(D4, F8)**. 뽑았다 꽂으면 장치가 **저장된 설정**으로 되돌아간다. 저장된 LM0/Trigger(Static + 저장 trigger)가 아닌 깜박임은 남지 않는다. (Clasp는 장치 키/Light 설정을 쓰지 않고 Save도 안 한다.) 
2. **Clasp 앱**: 재연결 시 **ledState 무효화 → 연결 준비(6.5: LED 프레임 재읽기) → 전체 LED 동기화(6.4)**로 **목표 상태**를 다시 쓴다. **P7f에서 모든 바인딩은 `steady`**(blink/pressFlash는 **P7g 미연결**). 진단 `LED 효과 시험`으로 쓴 Blink는 시험값이므로, 재연결 후 **steady(또는 앱 목표)로 복귀하고 깜박이지 않는 것이 정상.** P7f-result (5) "Save하지 않았으므로 시험 값이 남지 않아야 한다 + 원래 목표 상태로 돌아온다"와 일치. 
3. **`blink`의 영구 적용은 아직 아님**: 뽑았다 꽂았을 때 계속 깜박이게 하려면 그 키의 **목표에 blink를 저장**해야 한다. 이는 **D14 `ledEffect` 설정 연결 = P7g**(설계 6.4 재연결 시 24키 전체 동기화가 blink 목표를 다시 쓴다) + **장치 Save는 Clasp가 안 함(D4)**. 현재 P7f 코드는 blink를 `LEDPolicy`/`config.json`에 안 넣는다. 
4. **재연결 동작 자체가 확인됨**: 뽑았다 꽂은 뒤 (a) 미깜박→(장치 저장 복귀) (b) Clasp 재동기화→목표. 이번 P7f에서는 **시험값 미잔류 + 목표 복귀**가 목표이며, 이 관찰은 설계와 **모순이 아니라 근거**. **별도 수정 필요 없음.** 

### 차단/주요 여부
- 위 해석상 **차단·주요 없음.** (blink 영구 적용이 P7f 완료기준이 아님.) 
- 단, **P7g 설계 입력**: `ledEffect=blink` 바인딩 + 재연결 시 blink 목표 재쓰기 + (D4 따라 Clasp Save 안 함; Clasp 실행/연결 시마다 재동기화로 맞춤). 
