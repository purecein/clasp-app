# 인계 점검 1 — 로컬 LLM(OpenCode) 작업 인계

- 점검일: 2026-11-29 (Claude Code 메인 세션)
- 범위: P7e 마지막 기록(47eef64) 이후 — 4d6a53d(작업 방식 OpenCode), 5846046(P7f), d702d10(P7s), 54b06be(P7g 일부), 커밋되지 않았던 작업
- 원칙: 로컬 LLM이 쓴 progress.md·리뷰 기록은 그대로 믿지 않고, 코드를 설계(v0.25)와 직접 대조했다

## 0. 현재 상태와 보존

| 항목 | 결과 |
|---|---|
| 커밋하지 않은 작업 | 있었다. 지우지 않고 `wip/p7g-local` 브랜치를 만들어 커밋했다(c49b954). 내용: 설계 문서 v0.25, 화면 시안 v0.25, progress.md의 P7g 사용자 확인 결과(B1~B5), OpenCode 설정 변경(verifier 삭제 등). `main`은 54b06be에 그대로 있다 |
| 설계 문서·시안 버전 | 둘 다 **v0.25**다(wip 브랜치). main HEAD의 설계 문서는 v0.22라서, v0.25는 지금 wip 브랜치에만 있다 |
| CLAUDE.md | P7e 이후 **바뀌지 않았다**. 의도한 두 변경(결정 범위 D1~D15, D2 규칙 문장)이 **들어 있지 않다**. 같은 내용은 OpenCode용 `AGENTS.md`에만 있다(14행 "D1~D14(+D15…)", 95행 D2·D15 `AppActivator` 문장) |
| `.claude/agents/implementer.md` | 바뀌지 않았다 |
| 그 밖의 비코드 변경 | `AGENTS.md`(신규), `.opencode/agents/{implementer,orchestrator}.md`, `.opencode/opencode.jsonc`(신규, verifier는 만들었다가 삭제). Claude Code 작업에는 쓰이지 않는다. AGENTS.md에는 CLAUDE.md 규칙을 늘려 쓴 사본이 있어 두 파일이 어긋날 수 있다 |
| 태그 | `P7s-pass`, `P7g-pass`가 있다. `P7f-pass`는 없다. `P7g-pass`는 P7g 사용자 확인에서 차단 문제(B1)가 나오기 전에 붙었다 |

## 1. 공통 확인

| 항목 | 결과 |
|---|---|
| 빌드·테스트 | clean build 성공, **Swift 경고 없음**. 테스트 267개 통과, 실패 0 |
| Release 빌드 | 성공. 개발 메뉴 심볼(DeviceDiagnosticsMenu, DevMenu, PressFlashCandidate, previewPressHud)은 없다. 다만 P7f 시험 입력 상태 변수 `ledTest*`(8개)가 `#if DEBUG` 밖이라 Release에 남는다 |
| Save 금지 (D4) | Save 프레임은 FrameCodec 정의 말고는 쓰이지 않는다 |
| 대상 외 바이트 보존 (F6) | `patchLEDAndEffect`: RGB [27..29], [23] 하위 4비트, [24]만 바꾼다. [23] 상위 4비트는 읽은 값을 유지하고, [25][26]은 값이 있을 때만 바꾼다. 테스트가 실측 Key 20 프레임에서 허용 인덱스 밖 바이트가 모두 같은지 확인한다 |
| 직렬 큐 (6.6) | `setLED(keyID:color:effect:)`가 기존 `channel.serial` 블록 하나 안에서 보관 프레임 → 패치 → 쓰기 → 에코(1회 재시도)를 한다. 새 진단 `readLEDFrame`도 같은 큐를 쓴다 |
| 테스트 데이터 | 장치 바이트를 쓰는 새 테스트는 실측 `Captured.led20Response`·`keyMapping20Response`에서 대상 바이트만 바꾼 변형이다(P2·P4와 같은 기준). 지어낸 프레임은 없다. 효과·속도 테스트는 설계 D14·F17 표 값을 확인하는 순수 매핑 테스트다. 아무것도 검증하지 않는 테스트(`#expect(true)` 등)는 없다 |
| D2 | 대상 앱 활성화는 여전히 `TrialRunner` 한 곳뿐이다. D15(`AppActivator`)는 아직 구현되지 않았다(P7h) |

## 2. 단계별 판정

### 4d6a53d + wip의 OpenCode 설정 — **유지(사용자 결정 필요)**
- 앱 코드에 영향이 없다. Claude Code로 돌아오면 쓰이지 않는다. 지울지 둘지는 사용자가 정한다
- 위험: `AGENTS.md`의 규칙 사본은 CLAUDE.md와 따로 갱신돼 어긋날 수 있다(이미 D15 문장이 AGENTS.md에만 있다)

### P7f (5846046) — **유지**
- 설계와 맞는다. F17 효과 필드 읽기·쓰기, (색, 효과) `LEDState` 비교, steady·blink, pressFlash 후보 진단(DEBUG), 테스트는 실측 프레임 변형
- 사용자 확인을 마쳤다(progress.md, 설계 v0.24 "후보 8개 모두 조건 만족 [사용자 확인]")
- 경미(고치지 않음, 기록만):
  - `docs/gates/P7f-result.md`의 결과 표(pressFlash 8개 등)와 판정 칸이 비어 있다. 결과는 progress.md와 설계 문서에만 있다
  - `KeypadInputModel`의 `ledTest*` 상태 변수가 DEBUG 밖에 있다(Release에 남지만 쓰는 UI는 없다)
  - `P7f-pass` 태그가 없다

### P7s (d702d10) — **유지**
- 화면 구조만 바꿨다(사이드바 4항목, 키 상세 동작·LED 탭). 모델 변경은 화면 상태 enum뿐이고, draft·저장·키 찾기 경로는 그대로다. 사용자 확인을 마쳤다
- 경미: `SettingsScreenTests.screenChangeDoesNotDropScreenStateOfKeys`는 선택 키만 보고 draft는 보지 않아 검증이 약하다

### P7g 일부 (54b06be + wip의 사용자 확인 기록) — **고침(이어서)**
- 코드는 D14(v0.25)와 맞는다:
  - `ledEffect` 스키마와 효과→장치 변환(steady 0/0, blink 8/0 + [25][26], pressFlash 모양 9·3·15·14 × 트리거 1·3, Fade 계열은 [25] 안 씀)
  - 속도 프리셋 25/50/100, 직접 입력(ms→8ms 반올림, 1~255)
  - LEDPolicy가 색+효과를 목표로 계산하고 비교한다. 미리보기에 효과가 들어간다
- 사용자 확인(2026-11-29, wip progress.md)에서 나온 문제:
  - **B1 [차단] "누르면 반응" 효과가 앱에서 동작하지 않는다**(한 번 숨쉬기는 깜박거림). P7f 진단(효과만, 이미 켜진 키 20, [25]=100 보존)과 앱 경로(색+효과 한 프레임, [25]=속도 값 50)의 차이로 보인다. 원인은 장치 동작이라 **[미확인]**이다. 장치에서 프레임을 다시 읽어 보는 진단이 먼저 필요하고, 추측으로 고치지 않는다
  - **B2 [주요]** LED 탭에서 "켜짐 유지"가 아닌 효과를 고르면 레이아웃이 밀린다(KeyEditorView·BulkEditorView effectSection)
  - **B4 [주요]** 일괄 지정에서 바인딩 없는 키에 효과만 넣으면 조용히 건너뛰고 저장도 활성화되지 않는다. 안내 문구는 "색"만 말한다
  - B3(계속 깜박임 정상), B5(미리보기 3초 유지)는 문제 아님
- `P7g-pass` 태그는 B1이 나오기 전에 붙었다. 통과 기준을 만족하지 않으므로 떼는 것이 맞다
- **이어서 고칠지, P7s 끝에서 다시 시작할지 — 제안: 이어서 고친다.** 이유:
  1. 스키마·변환·정책·미리보기 코드가 설계 표와 맞고, 테스트가 장치 바이트를 지어내지 않는다. 다시 해도 같은 설계로 같은 코드가 나온다
  2. 문제 셋 중 B2·B4는 화면·안내 국소 수정이다. B1은 코드 결함이 확인된 것이 아니라 장치 동작 [미확인]이라, 다시 만들어도 같은 진단이 필요하다
  3. 다시 시작하면 사용자가 이미 확인한 B3·B5와 저장 형식(ledEffect)까지 다시 확인해야 한다

## 3. 사용자 결정이 필요한 것
1. **CLAUDE.md**: 의도한 두 변경을 메인 세션이 직접 넣을까? 제안 문구:
   - 문서 절: "결정은 4장 D1~D15, 8.8, 11장"
   - D2 줄: "동작은 대상 앱이 최전면일 때만 그 PID로 보낸다. 앞에 없으면 실행하지 않는다. 대상 앱을 앞으로 가져오는 코드는 앱 열기 동작(D15)과 설정 창 실행해 보기(②)에만 두고, 둘은 같은 활성화 코드(AppActivator)를 쓴다(D2)"
2. **브랜치**: `wip/p7g-local`(설계 v0.25 포함)을 main에 합칠까(fast-forward)? 합치지 않으면 main의 설계 문서는 v0.22다
3. **OpenCode 파일**(`AGENTS.md`, `.opencode/`): 둘까, 지울까?
4. **P7g**: 이어서 고칠까(제안), P7s 끝(d702d10)에서 다시 시작할까?
5. **태그**: `P7g-pass`를 뗄까(제안: 뗀다)? `P7f-pass`를 5846046에 붙일까?
