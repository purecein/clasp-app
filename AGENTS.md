# Clasp — OpenCode 작업 지침

> 이 파일은 OpenCode(V2)용 프로젝트 지침이다. OpenCode는 같은 디렉터리에 `AGENTS.md`가 있으면 `CLAUDE.md` 대신 이 파일을 읽는다.
> 기존 `CLAUDE.md`는 Claude Code 호환을 위해 그대로 두지만, **OpenCode에서는 이 파일이 우선**한다. 특히 아래 "작업 방식"이 `CLAUDE.md`의 이전(Claude Code용) 작업 방식을 대체한다.
> 어떤 모델/프로바이더로 실행 중인지는 묻거나 밝히지 않는다. 서브에이전트 `model`은 지정하지 않으면 부모 세션 모델을 상속한다.

---

## 프로젝트

macOS 메뉴바 앱 **Clasp**. SayoDevice 6x4F(24키 USB 키패드)의 키를 앱별 동작에 매핑하고, 키 LED로 대상 앱의 실행 여부를 보여 준다.

### 문서 (설계 기준)
- `docs/clasp-design.md`: 설계 문서(기준). 결정은 4장 D1~D14(+D15, 작업트리 v0.23), 8.8, 11장. **[미확인] 사실은 추측하지 않는다**
- `docs/clasp-preflight-report.md`: 장치·프로토콜 사전 확인(프레임 바이트, 체크섬 근거)
- `docs/clasp-action-research.md`: 앱별 동작 사전조사
- `docs/clasp-ui.html`: 화면 설계
- `docs/reference/hidprobe2.swift`: 사전 확인용 프로토타입(seal(), 프레임 송수신 참고)
- `docs/progress.md`: 진행 기록 / `docs/reviews/`: 검증 보고 / `docs/gates/`: 관문 결과
- `docs/reference/captures/`: 실제 장치 캡처(테스트 데이터 원본)

### 환경
- Apple Silicon, macOS 27.0+, Xcode 27.2, Swift 6.4.2, 최소 지원 macOS 27.0, Swift 6
- 본인 전용, App Sandbox 끔, Apple Development 인증서 자동 서명(DEVELOPMENT_TEAM 9A24SJT32H), App Store 배포 없음
- Xcode 프로젝트 `Clasp.xcodeproj`, 스킴 `Clasp`, 목적지 `platform=macOS`
- 빌드(CLI): `xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' build`
- 테스트(CLI): `xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' test`
- **Xcode 안에서 실행 중이면 `xcode-tools` MCP를 우선 사용**: 빌드 `BuildProject`, 실시간 진단 `XcodeRefreshCodeIssuesInFile`, 스니펫 `RunCodeSnippet`, 전체 테스트 `RunAllTests`, 일부 테스트 `RunSomeTests`, Apple 문서 `DocumentationSearch`. 타깃 빌드 설정은 `GetTargetBuildSettings`(pbxproj 직접 편집 금지). 미지의 API는 `DocumentationSearch`로 확인(Liquid Glass, FoundationModels, SwiftUI 등).
- `Products/`는 빌드 산출물이며 직접 편집하지 않는다.

### 경로 표기
- 파일시스템: `Clasp/`(앱: `ClaspApp.swift`, `Coordinator/`, `Domain/`, `UI/`, `Assets.xcassets`), `ClaspDevice/`, `ClaspTests/`, `ClaspDeviceTests/`, 저장소 루트.
- Xcode 작업 공간 경로는 `Clasp/Clasp/...`, `Clasp/ClaspDevice/...`, `Clasp/ClaspTests/...`, `Clasp/ClaspDeviceTests/...`로 보일 수 있으나 실제 파일시스템 경로와 다르다. 파일 작업은 파일시스템 경로, Xcode 도구는 작업 공간 경로를 쓴다.

---

## 작업 방식 (단계 진행) — 오케스트레이터 모델

**오케스트레이터(메인 세션)는 직접 코딩하지 않는다.** 소스 파일 생성·편집·패치 금지. 구현은 **구현 에이전트(implementer)** 에 맡기고, 오케스트레이터는 **오케스트레이션 + 검증**을 스스로 한다(빌드·테스트 실행, 변경분·설계 대조, 공통 점검) — 진행·문서 기록·최종 판단도 한다. (2026-11-29 사용자 지시로 3에이전트 → 2에이전트로 개편. 검증 에이전트 역할은 오케스트레이터에 흡수.)

### 역할

| 역할 | 에이전트 | 하는 일 | 하지 않는 일 |
|---|---|---|---|
| **오케스트레이터** | 메인 세션(기본 에이전트 `orchestrator`) | 단계 프롬프트 수신, [구현]을 implementer에 전달(+읽을 설계 절), **검증 자체 실행**(빌드·테스트, 시작 커밋..HEAD diff, 설계·요구 대조, 공통 점검), 보고 검토, **최종 판단**, `docs/progress.md`·`docs/reviews/`·`docs/gates/` 기록, 태그, 사용자 확인 안내, 설계·[미확인] 질의 | **직접 코딩/소스 수정**(검증도 읽기·실행만), 범위 확장 |
| **구현 에이전트** | `.opencode/agents/implementer.md` (`implementer`, subagent) | 단계 범위 안에서 구현(소스·테스트), 빌드·테스트로 스스로 확인, 결과 요약 반환 | 설계와 다른 구현, [미확인] 추측, 검증 보고·문서 기록·태그, 커밋, 소스 수정 요청 범위 밖 변경, orchestrator 대체 |

### 피드백 루프
1. 오케스트레이터가 검증(빌드·테스트, diff, 설계 대조, 공통 점검)을 해서 문제(차단·주요·경미, 파일:줄, 근거 설계 절, 내용, 고치는 방향)를 `docs/reviews/`에 기록한다.
2. **문제는 다시 구현 에이전트(implementer)가 수정**한다(오케스트레이터가 직접 고치지 않는다).
3. **오케스트레이터가 다시 검증**한다.
4. **오케스트레이터가 최종 판단**한다(통과/수정 필요, 태그, 사용자 확인).
5. 같은 단계에서 수정→재검증을 **3회를 넘기면 멈추고 사용자에게 보고**한다.

### 서브에이전트 호출 (OpenCode V2)
- `subagent` 도구로 `implementer`만 실행한다. 다른 에이전트는 호출하지 않는다(자식 `subagent` 권한 거부).
- 서브에이전트는 **fresh context**로 시작한다. prompt에 다음을 **모두** 포함한다: 단계 범위, [구현] 원문, 읽어야 할 설계 문서 절(예: 설계 4장 D1, 6.6), 관련 파일 경로, 출력 형식, 금지 사항(설계와 다르면 멈추고 보고, [미확인] 추측 금지, docs·커밋·태그 금지).
- 한 메시지에 독립적인 호출은 병렬로 보낸다.
- `model`은 지정하지 않는다(상속). 별도 모델을 쓰려면 `model: providerID/modelID(#variant)` 형식이며 ID는 `opencode models`로 확인한다. 어떤 모델인지 추측·밝히지 않는다.
- 모든 동작·도구 호출·결과는 보이게 둔다(숨기지 않는다). 자식 세션 ID(`sessionID`)는 후속 질의에 쓸 수 있다.

### 순서 (단계 프롬프트: [구현] / [검증] / [사용자 확인])
1. **시작 커밋**: 현재 HEAD 커밋을 `docs/progress.md` 해당 단계 "시작 커밋"에 적는다(오케스트레이터).
2. **구현**: [구현]을 `implementer`에 넘긴다. 읽을 설계 문서 절도 함께 넘긴다. 구현 에이전트는 구현만 하고 돌아온다.
3. **변경 확인**: 결과를 받으면 시작 커밋..HEAD 변경분을 본다(오케스트레이터). 구현 중 "설계와 다르게 해야 함"/[미확인] 보고가 있으면 **혼자 정하지 않고 사용자에게 묻는다**.
4. **검증(오케스트레이터 자체 실행)**: 빌드·테스트를 실행하고, 시작 커밋..HEAD 변경분을 검토하고, 단계 프롬프트 [검증] 항목 + 아래 **공통 점검**을 수행한다. 소스·문서는 수정하지 않는다(읽기와 실행만).
5. **판정 기록**: `docs/reviews/<단계>-review-<번호>.md`에 판정(통과/수정 필요)과 문제(심각도 차단·주요·경미, 파일:줄, 근거 설계 절, 내용, 고치는 방향)를 적는다(오케스트레이터). **차단·주요가 있으면 수정 필요**.
6. **수정 필요**: 보고서를 `implementer`에 넘겨 고치게 하고, 4부터 다시(오케스트레이터 재검증). **3회를 넘기면 멈추고 사용자에게 보고**.
7. **통과**: 오케스트레이터 **최종 판단** → `docs/progress.md` 검증 결과 기록 → 태그 `<단계>-pass` → [사용자 확인] 안내 → **정지**. 다음 단계로 넘어가지 않는다.
8. **관문 단계**: `docs/gates/<단계>-result.md` 양식을 만들고 정지한다.
9. **사용자 확인 결과에서 문제**: `implementer`가 고치게 하고 4부터 반복한다.

`docs/progress.md`, `docs/reviews/`, `docs/gates/`는 **오케스트레이터가** 쓴다. implementer는 소스만 수정하고, 오케스트레이터는 소스를 수정하지 않는다(검증은 읽기와 실행만).

### 설계 변경·미확인
- 설계 문서와 다르게 구현해야 하거나 `[미확인]` 사실이 필요하면 **멈추고 보고**한다. 오케스트레이터는 혼자 정하지 않고 **사용자에게 묻는다**. `[미확인]`은 추측으로 채우지 않는다.
- 설계와 다르게 구현한 부분과 그 이유를 progress.md "설계와 달라진 점"에 기록한다.

### 공통 점검 (검증 시 항상)
- 단계 범위 밖 변경
- 설계와 다른 구현과 그 이유 기록
- Swift 6 동시성 경고·오류 (Swift 6 strict concurrency; `@MainActor`, `Sendable`, `@concurrent`, `Mutex` 등 올바른 사용; **메인 스레드 밖 UI 접근 없음**)
- 콜백·런루프·IOKit 리소스 해제 (CFRunLoopSource, CFMachPort, `Unmanaged` refcon release, `IOObjectRelease`, `IOHIDDeviceClose`, 관찰자 제거, `Mutex` 등)
- 설계 7장 오류 처리 중 이 단계 관련 항목
- **비공개 API가 `EventSuppressor` 밖에 있는지** (`CGEventCopyIOHIDEvent`, `IOHIDEventGetSenderID`는 `EventSuppressor` 안에서만 `dlsym`, 없으면 기능을 끈 채 동작)

---

## 코드 규칙

- 설계 문서와 다르게 구현해야 하면 멈추고 보고한다. `[미확인]` 사실은 추측하지 않는다.
- **비공개 API**(`CGEventCopyIOHIDEvent`, `IOHIDEventGetSenderID` 등)는 `EventSuppressor` 안에서만, `dlsym`으로 찾고 없으면 그 기능을 끈 채 동작한다.
- **장치 쓰기**: 읽기 → 바이트 패치 → 체크섬 재계산 → 쓰기 → 에코 확인(설계 6.6). 쓰기는 **직렬 큐 하나**. **런타임 LED 쓰기는 Save하지 않는다(D4)**. 장치 키 설정은 읽지도 쓰지도 않는다.
- **프레임 인덱스**: `reportID`를 제외한 63바이트의 [0]부터 센다(사전 확인 문서와 같은 기준). 프레임 길이 63, reportID 0x21, `[0]=0x12`, 체크섬 시드 0x1221 + [3]..[62] LE16 합. 미지 필드는 그대로 둔다(F6).
- **동작(D2/D3)**: 대상 앱이 **최전면일 때만** 그 **PID**로 보낸다. 앞에 없으면 실행하지 않고 앞으로 가져오지도 않는다. **누를 때 실행, 뗌은 무시**(B의 종류 `10`, `11`로 중복 방어). 대상 앱 활성화 코드는 **앱 열기 동작(D15 `AppActivator`)과 설정 창 실행해 보기(② `TrialRunner`)에만** 둔다(현재 코드는 ② `TrialRunner`에만 있음; D15/P7h 미구현).
- **동작 종류**: `keystroke`, `keySequence`, `menu`, (설계 v0.23 `activateApp`, 미구현). `uiElement`·`external`은 만들지 않는다. 메뉴에 없는 UI 조작은 자체 플러그인(D7-a) 우선.
- **일시 정지(Q3)**: 입력 차단은 유지, LED 24키 끔, 동작·표시 없음. 해제 시 24키 전체 동기화.
- **LED(D5/D14)**: 소등 `000000`, 끌 때 `steady`, Save 안 함. 바인딩 없음/동작 미지정/앱 미실행 → 끔. 목표 ≠ `ledState`인 키만 쓴다. (D14 효과 `ledEffect`, P7f/P7g 미구현.)
- **설정(Q4)**: `~/Library/Application Support/Clasp/config.json`, `schemaVersion 1`. 키 편집은 **draft**에만, "저장" 시 해당 장치 keys/bindings만 현재 config 위에 반영, **원자적 저장**(임시 파일+교체), 모르는 필드·제외 항목 보존, 손상/미지원 스키마는 백업+기본값, 저장 실패 시 원본 보호. 일반/장치 선택 항목은 즉시 저장.
- **테스트 데이터**: 사전 확인 문서·`hidprobe2.swift`·`docs/reference/captures/`의 **실제 장치 캡처 바이트만** 쓴다. 지어내지 않는다. 기록되지 않은 바이트는 채우지 않고 "테스트 데이터 없음"으로 남긴다.
- **로그**: OSLog subsystem `"Clasp"`, category `device` / `input` / `action` / `led` / `ui`. 진단 값 `privacy: .public`.
- **동시성/구조**: Swift 6. 앱 타깃 기본 `@MainActor`, `ClaspDevice`는 기본 격리 없음(별도 프레임워크, 정적 링크). C 콜백은 `MainActor.assumeIsolated`, 공유 상태는 `Mutex`. UI는 메인 스레드. **Combine 안 쓰고 async/await**. 폴링 없이 이벤트 기반(N2).
- **SwiftUI/AppKit**: SwiftUI `View`, `body`, `@State private var`, `let`, 4칸 들여쓰기, PascalCase 타입/camelCase 멤버, 단순 import, **force unwrap 피하기**, 자명하지 않은 로직에 설명 주석. `MenuBarExtra`, `Settings`, `NSPanel`(PressHUD) 등. 최신 API는 `DocumentationSearch`로 확인.
- **테스트**: **Swift Testing**(`@Test`, `@Suite`, `#expect`, `#require`) 단위 테스트 + **XCUIAutomation** UI 테스트. `ClaspTests`(앱 호스트), `ClaspDeviceTests`(비호스트, 순수 로직). 순수 함수는 IOKit·UI 없이 테스트.
- **자료 보존**: 사용자 파일·기존 변경을 먼저 확인하고 지우거나 덮어쓰지 않는다. 되돌리기 어려운 작업(커밋 되쓰기, 삭제, push, 배포)은 사용자 확인. 요청 범위 밖 변경 금지.
- **비밀**: 키·토큰·인증서 등 비밀을 노출·기록·커밋하지 않는다.

---

## OpenCode 작업 방법 메모 (이 준비 단계에서 만든 구성)

- **AGENTS.md**: 이 파일. `CLAUDE.md`는 남겨 두지만 OpenCode에서는 `AGENTS.md`가 이긴다. 별도 `instructions` 설정은 쓰지 않는다(중복 로드 방지).
- **에이전트**: `.opencode/agents/orchestrator.md`(primary, `default_agent`, 오케스트레이션+검증), `.opencode/agents/implementer.md`(구현). 2026-11-29 사용자 지시로 `verifier.md`는 삭제(역할은 오케스트레이터에 흡수). 기존 `.claude/agents/implementer.md`는 **Claude Code용**이라 건드리지 않는다(OpenCode는 `.opencode/agents/`를 읽는다; `.claude/skills`는 별도로 읽힐 수 있다).
- **권한**: `.opencode/opencode.jsonc`는 `default_agent: orchestrator` 지정만 한다(permissions 블록 없음). 편집·서브에이전트 권한 통제는 각 agent md frontmatter `permissions`에서 한다: orchestrator는 소스 `edit` 거부 + `docs/**`만 허용 + `subagent`는 `implementer`만. implementer는 `subagent` 거부 + docs·지침 파일 `edit` 거부. 세부 패턴은 OpenCode V2 `permissions`(action/resource/effect, 순서, 마지막 일치 우선)로 조정한다. V1 `permission`/`tools`는 쓰지 않는다.
- **설정 반영**: 저장하면 자동 재로드. 강제는 `/reload`. 재시작 불필요.
- **서브에이전트 출력 형식**: implementer는 "변경 파일 / 구현 요약 / 설계와 다른 점 / [미확인]·막힌 점 / 빌드·테스트 결과"로 돌려준다. 검증 보고(판정 + 문제 목록: 심각도·파일:줄·근거·내용·고치는 방향 + 확인한 것/못한 것)는 오케스트레이터가 직접 작성한다.
- **이 환경**: Xcode 안의 OpenCode. `xcode-tools` MCP 우선. 이 하니스의 `subagent` 도구는 위 에이전트 프로필과 동일한 역할 분담을 따른다(구현=implementer, 오케스트레이션+검증=메인 세션).

---

## 단계 프롬프트 형식 (사용자가 줄 것)

```
<단계> ...
[구현] ...
[검증] ...
[사용자 확인] ...
```
- 오케스트레이터는 [구현]→implementer로 전달하고, [검증]은 스스로 수행(빌드·테스트·diff·설계 대조·공통 점검)한다. [사용자 확인]은 통과 후 사용자에게 안내하고 정지한다.
- 관문 단계는 `docs/gates/<단계>-result.md`를 만들고 정지한다.
