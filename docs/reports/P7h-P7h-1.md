# P7h-1 앱 열기 동작 (D15)

기준은 main `c0985fa`와 설계 v0.26이다. `docs/progress.md`의 P7h AC1~AC7을 그대로 적용했다.

## 인수 조건

| 조건 | 상태 | 근거 |
|---|---|---|
| AC1 | NOT_VERIFIED | `AppActivator`가 실행 중인 인스턴스를 선택하고 숨김 해제, 직접 활성화, Workspace 경로, PID 최전면 확인 및 결과 반환을 담당한다. 사용 환경에서 Clasp가 뒤에 있을 때의 동작과 최소화 복원은 확인이 필요하다. |
| AC2 | NOT_VERIFIED | 대상 앱 활성화 호출은 `AppActivator`에 모았다. ②는 같은 실행기를 사용하고 일반 동작의 150ms 대기와 전송 직전 PID 판정을 유지한다. 기존 ②의 실행 결과는 재현 확인이 필요하다. |
| AC3 | NOT_VERIFIED | `BindingStore`가 사용하는 `ActionSpec`에서 `{"type":"activateApp"}`을 양방향 변환한다. 스키마 버전과 기존 타입 파서는 유지했다. 기존 테스트와 파일 왕복 테스트를 컴파일했다. |
| AC4 | NOT_VERIFIED | `PressDecision`은 앱 열기에서만 D2 판정을 건너뛴다. 키패드는 Q5 키 찾기를 우선하고 Q3에서 동작하지 않는다. 대기 중인 앱 열기와 후속 활성화 요청에는 Q3·Q5 상태를 다시 확인한다. 앱 열기 경로에는 AX 권한 검사가 없다. 장치·권한 조합은 확인이 필요하다. |
| AC5 | NOT_VERIFIED | 실행 상태와 상세 결과를 HUD에 전달한다. 앱 열기 성공은 선택된 PID의 창을 기준으로 화면을 고른다. 창이 없으면 기존 Q6 마우스 화면 선택을 사용한다. 기존 비활성 패널의 포커스 설정을 유지했다. |
| AC6 | NOT_VERIFIED | 설정 동작 탭에 입력 없는 앱 열기 설명을 추가했다. 격자에는 동작 요약인 '앱 열기'가 나타난다. ② 활성화 조건과 편집값 유지 테스트를 컴파일했다. 실제 UI는 확인이 필요하다. |
| AC7 | NOT_VERIFIED | 순수 판정·변환 테스트를 추가하고 기존 단언을 보존했다. 테스트 실행은 Claude가 담당한다. 변경 범위, Swift 6 진단, 메인 액터 경계를 아래에서 확인했다. |

## 구현 및 확인 범위

- 실행 중인 앱은 최전면 PID와 Clasp 시작 이후의 Workspace 활성화 알림을 우선한다. 기록이 없는 인스턴스끼리는 PID 순으로 선택한다. 시작 전의 활성화 이력은 조회하지 않는다.
- 실행 중인 앱은 직접 활성화에 최대 1초를 주고, 전체 2초 안에서 Workspace를 시도한다. Clasp가 활성 상태일 때 `yieldActivation(to:)`을 사용한다. 대상에 보이는 일반 창이 없으면 D15에서 앱 단위 Workspace 다시 열기를 요청한다. 미실행 앱은 설치 URL에 Workspace 열기를 먼저 요청하고, 필요하면 직접 활성화를 시도한다. 미실행 경로의 전체 확인 한도는 10초다. 두 시도 모두 실제 선택 PID가 앞에 있는지 확인한다.
- Workspace는 URL로 앱을 직접 열기 때문에 동일 URL에서 실행 중인 여럿 중 특정 PID를 지정할 수 없다. 이 경우 직접 활성화만 사용한다. Workspace의 최소화 복원은 대상 앱의 다시 열기 처리에 의존한다. Q6 창 조회는 최소화 창과 창이 없는 상태를 구분하지 않는다. 이 두 경우와 Clasp가 앞에 없을 때의 활성화는 앱 실행 금지 환경에서 확인할 수 없어 작업 상태를 PARTIAL로 기록했다. [Apple Workspace 구성](https://developer.apple.com/documentation/appkit/nsworkspace/openconfiguration/activates) · [Apple 재열기 처리](https://developer.apple.com/documentation/appkit/nsapplicationdelegate/applicationshouldhandlereopen(_:hasvisiblewindows:))
- Workspace에 이미 제출한 열기 요청은 확인 시간 초과나 Q3·Q5 상태 변경 뒤에도 운영체제에서 마무리될 수 있다. 시간 초과 뒤의 응답은 UI에 반영하지 않고, Q3·Q5가 적용되면 이후 활성화 요청을 보내지 않는다.
- 앱 열기 결과의 설치·실행 오류·최전면 시간 초과는 실패 문구와 기존 D13 알림 경로로 보낸다. Workspace 오류 로그에는 도메인과 코드만 넣는다.
- 코드 리뷰에서 Workspace 콜백은 약한 참조로 결과 전달 객체를 잡고 메인 액터에서 상태를 변경함을 확인했다. 대기에는 상한이 있고 동기 잠금은 없다. PID 이력은 종료 때 제거되며 기존 앱 관찰 토큰의 정리 경로를 유지한다. 일반 D2 동작의 AX·키 전송 경계와 장치 입력·LED 정책은 기존 경로를 사용한다. 메모리·레이스·성능의 실행 계측은 하지 않았다.

## 빌드 및 기술 검증

모든 Xcode 작업은 아래 공통 옵션을 사용했다.

```sh
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' \
  -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO \
  OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' <action>
```

- `build` 종료 코드 0, `BUILD SUCCEEDED`. 컴파일 오류와 Swift 경고는 0건. App Intents 미사용 안내 경고 1건과 CoreSimulator 서비스 진단이 있었다. 로그 `/tmp/clasp-p7h-build.log`.
- `build-for-testing` 종료 코드 0, `TEST BUILD SUCCEEDED`. Swift 경고 0건. `/tmp/clasp-codex-dd/Build/Products/Clasp_macosx27.2-arm64.xctestrun` 생성. 로그 `/tmp/clasp-p7h-build-for-testing.log`.
- `analyze` 종료 코드 0, `ANALYZE SUCCEEDED`. Swift 6 메인 액터 경계는 컴파일러와 소스 검토로 별도 확인했다. 로그 `/tmp/clasp-p7h-analyze.log`.
- `git diff --check` 통과. 추적 파일의 변경 목록과 새 파일이 모두 위임 범위에 속한다. 앱 실행, 타 앱 실행·활성화, 장치 쓰기, 실제 설정 파일 접근, Git 변경 명령은 실행하지 않았다.
- `xcodebuild test`는 이 환경의 실행 제한에 따라 실행하지 않았다. Claude가 최신 소스로 전체 테스트를 실행한다. Instruments·Thread Sanitizer·실제 장치 회귀 검증은 미실행이다.

### 대상 앱 활성화 호출 위치

`rg -n 'activate\(|openApplication|yieldActivation|NSWorkspace.shared.open|AXRaise|kAXFrontmost' Clasp ClaspDevice` 결과이다. `AXRaise`와 `kAXFrontmost`는 일치가 없다. `AccessibilityPermission.swift`의 URL은 시스템 설정의 권한 안내용이다. `NSApp.activate()` 4곳은 Clasp 자체 창용이다.

```
Clasp/Domain/AccessibilityPermission.swift:46:            NSWorkspace.shared.open(url)
Clasp/Domain/AppActivator.swift:101:                Logger.action.info("앱 다시 열기 확인 방식=NSWorkspace.openApplication pid=\(pid, privacy: .public)")
Clasp/Domain/AppActivator.swift:103:                logFrontmost(app, method: "NSWorkspace.openApplication")
Clasp/Domain/AppActivator.swift:120:                logFrontmost(app, method: "NSWorkspace.openApplication")
Clasp/Domain/AppActivator.swift:136:        if canYield { NSApp.yieldActivation(to: app) }
Clasp/Domain/AppActivator.swift:137:        app.activate()
Clasp/Domain/AppActivator.swift:138:        return canYield ? "yieldActivation + activate" : "activate"
Clasp/Domain/AppActivator.swift:166:        workspace.openApplication(at: url, configuration: configuration) { [weak reply] app, error in
Clasp/ClaspApp.swift:19:            NSApp.activate()
Clasp/ClaspApp.swift:65:            NSApp.activate()
Clasp/UI/MenuBarContent.swift:97:            NSApp.activate()
Clasp/UI/SettingsModel.swift:178:        NSApp.activate()
```

## Claude 인수와 사용자 확인

선행 조건은 최신 변경으로 빌드한 Clasp, macOS GUI, 지원 키패드, 설치된 대상 앱, 기존 동작을 검증할 별도 키다. 화면 선택은 두 화면에서 확인한다.

1. 설정에서 앱 열기를 선택한다. 설명과 격자 문구를 확인하고 기존 종류로 돌아갔을 때 입력이 유지되는지 확인한다. 대상 앱이 꺼져 있을 때 ②를 실행하고 기존 세 종류의 ②도 확인한다. 저장 후 재실행하여 앱 열기와 기존 바인딩을 다시 확인한다.
2. 설정 창을 닫고 Clasp가 최전면이 아닌 상태에서 앱 열기 키를 누른다. 대상 앱을 종료한 경우, 다른 앱 뒤, 숨김, 모든 창 최소화, 이미 앞에 있는 경우를 각각 재현한다. 실제 최전면 PID와 결과 문구, 콘솔의 `action` 활성화 방식 로그를 대조한다. 같은 Bundle ID의 두 인스턴스는 Clasp 시작 뒤 순차적으로 활성화한 후 가장 최근 PID가 선택되는지 확인한다.
3. 미설치 대상과 실행·활성화 실패 시 이유를 확인한다. HUD를 끄면 실패 알림이 한 번 뜨는지 확인한다. 창이 없는 대상의 HUD가 마우스 화면에 표시되고 창이 있으면 해당 화면에 표시되는지 확인한다. HUD 전후의 최전면 앱이 같은지 확인한다.
4. 일시 정지 중에는 동작과 HUD가 없어야 하고, 설정 창이 열려 있으면 키 찾기만 해야 한다. 손쉬운 사용 권한을 끈 상태에서 앱 열기는 되고 기존 동작과 입력 차단에는 7장 규칙이 적용되는지 확인한다. 종료한 앱의 앱 열기 키는 LED가 꺼진 상태에서도 동작하는지 확인한다.
5. `xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' test`로 전체 테스트를 실행해 성공 수와 실패 수를 기록한다. 순수 판정·변환에 대한 추가 테스트와 기존 회귀 테스트를 함께 확인한다.
