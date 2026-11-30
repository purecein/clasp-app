# 진행 기록

## P0 프로젝트 골격

### 시작 커밋
3d9b352

### 한 일
- Xcode 프로젝트를 macOS 전용으로 정리: SUPPORTED_PLATFORMS/SDKROOT macosx, iOS·visionOS 설정 제거, MACOSX_DEPLOYMENT_TARGET 27.0, SWIFT_VERSION 6, ENABLE_APP_SANDBOX NO(ENABLE_USER_SELECTED_FILES, REGISTER_APP_GROUPS 제거), INFOPLIST_KEY_LSUIElement YES, CODE_SIGN_STYLE Automatic, CODE_SIGN_IDENTITY "Apple Development". DEVELOPMENT_TEAM(9A24SJT32H)은 그대로 둠.
- SwiftUI App 생명주기 + `MenuBarExtra`(.menu 스타일) + `Settings` 장면. 템플릿 ContentView.swift 삭제.
- 메뉴(한국어): 손쉬운 사용 허용 여부 표시, "손쉬운 사용 권한 요청"(AXIsProcessTrustedWithOptions, prompt), "설정…"(빈 설정 창), "종료".
- OSLog 로거 `Logger.device/input/action/led/ui`(subsystem "Clasp")를 Clasp/Logging.swift 한 곳에 정의. 메뉴 동작(권한 요청, 설정 열기, 종료, 권한 상태 변경)에 ui 로그.
- 폴더(설계 5.1 계층): Clasp/UI, Clasp/Coordinator(.gitkeep), Clasp/Domain(AccessibilityPermission.swift), 장치 계층은 별도 모듈 ClaspDevice.
- 별도 모듈 판단: **프레임워크 타깃 ClaspDevice를 둠**(테스트 타깃 ClaspDeviceTests, Swift Testing). 이유: (1) 앱 타깃은 SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor라 직렬 큐에서 쓰는 장치 계층에 맞지 않는데, 모듈을 분리하면 기본 격리 없음(nonisolated)으로 둘 수 있음. (2) FrameCodec 같은 순수 함수를 UI·앱 생명주기와 무관하게 단위 테스트(앱 호스팅 없음)할 수 있음. (3) 기기 중립 구조(N5)에서 UI 의존을 컴파일 단계에서 막음. 로컬 Swift 패키지 대신 프레임워크를 고른 이유는 새 프로젝트 형식(project.xcproj)과 Xcode 타깃 템플릿(XcodeNewTarget)으로 안전하게 만들 수 있어서. P0에서는 골격(빈 enum ClaspDeviceModule)과 스모크 테스트 1개만 둠. 앱 타깃이 아직 ClaspDevice를 링크하지 않음(기능 코드가 생기는 P2 이후 연결).
- 공유 스킴 Clasp.xcodeproj/xcshareddata/xcschemes/Clasp.xcscheme 작성(테스트 액션에 ClaspDeviceTests 포함).
- 메뉴 열림 감지: `NSMenu.didBeginTrackingNotification`을 `NotificationCenter.notifications(named:)` async 시퀀스로 관찰해 열릴 때마다 AXIsProcessTrusted()를 다시 확인. 근거: MenuBarExtra .menu 스타일에서 onAppear가 열 때마다 호출되는지 문서(DocumentationSearch)로 확인되지 않음. 타이머 폴링 없음(N2). 관찰 Task는 isolated deinit에서 취소.
- 설정 창: `Settings` 장면 + `@Environment(\.openSettings)` 호출 후 `NSApp.activate()`로 앞으로 가져옴(LSUIElement 앱은 활성화하지 않으면 뒤에 뜰 수 있음).
- .gitignore 추가(xcuserdata, DerivedData, build). 최초 커밋에 들어 있던 Clasp.xcodeproj/xcuserdata를 추적에서 제거.
- reference/hidprobe2.swift를 docs/reference/로 이동(내용 변경 없음). CLAUDE.md, .claude/agents/implementer.md, docs/gates/P0-result.md 작성.
- 명령줄 빌드·테스트: CLAUDE.md의 명령 두 개. 둘 다 성공 확인(서명은 Apple Development, 팀 9A24SJT32H로 자동 서명 성공).

### 설계와 달라진 점
- 없음. (5.1의 계층 중 장치 계층을 Clasp/Device 폴더가 아니라 ClaspDevice 모듈로 둔 것은 구조 선택이며 설계 내용과 충돌하지 않음.)
- Logger 정의는 앱 타깃에만 있음. ClaspDevice 모듈이 로그를 남기게 되면(P3 이후) 모듈 안에 같은 category 정의를 추가하거나 공유 방식을 정해야 함.

### 사용자 확인 필요 항목
- 메뉴를 열 때마다 손쉬운 사용 상태 표시가 갱신되는지(시스템 설정에서 권한을 바꾼 뒤 메뉴를 다시 열어 확인). 명령줄 환경에서는 메뉴를 열어 볼 수 없어 실제 갱신은 미검증. SwiftUI가 추적 중인 메뉴 항목을 즉시 갱신하지 않으면 한 번 늦게 반영될 수 있음.
- "설정…" 클릭 시 빈 설정 창이 앞으로 나오는지.
- 서명 팀(9A24SJT32H)을 Xcode에서 확인하고, 다시 빌드해도 손쉬운 사용 권한이 유지되는지(docs/gates/P0-result.md).
- Dock 아이콘 없음, 메뉴바 아이콘 표시, 종료 동작.

### 다음 단계로 넘길 것
- ClaspDevice 모듈에 FrameCodec(P2)을 추가하고 앱 타깃에 링크·임베드.
- Clasp/Coordinator는 .gitkeep만 있음(P6).
- 입력 모니터링 권한(5.4)은 P0에서 다루지 않음.
- 손쉬운 사용 상태 UI는 8.1의 아이콘 상태(경고) 표시로 확장될 수 있음. 현재 메뉴바 아이콘은 SF Symbol "keyboard" 임시값.

### 검증 결과
- 2026-11-24 P0-review-1: 통과. 차단·주요 없음, 경미 2건(docs/reviews/P0-review-1.md)
- 명령줄 clean build·test 성공. Info.plist(LSUIElement, 최소 27.0), 서명(Apple Development, 9A24SJT32H), Sandbox 엔타이틀먼트 없음 확인
- 메뉴를 열 때마다 손쉬운 사용 상태가 갱신되는지는 코드로만 확인함. 실행 확인은 관문 사용자 확인 3에서 한다


## P1 D1 확인: EventSuppressor 프로토타입

### 시작 커밋
801c906

### 한 일
- ClaspDevice 모듈(기본 격리 없음)에 추가
  - `Logging.swift`: Logger.device/input/action/led/ui를 public으로 정의(앱의 Clasp/Logging.swift 삭제, 앱은 `import ClaspDevice`). 진단 값은 `privacy: .public`.
  - `SuppressionPolicy.swift`: `KeypadRegistryIDs`, `SuppressionPolicy.evaluate`(순수 함수), `KeypadIDStore`(Mutex 보호, 장치 포인터 -> 인터페이스·registry ID).
  - `KeypadFinder.swift`: 임시 장치 찾기("P3에서 DeviceCatalog로 바뀐다" 주석). IOHIDManager로 VID 0x8089/PID 0x0008 매칭, A(0x01/0x06)·B(0xFF00/0x01)를 PrimaryUsagePage/PrimaryUsage로 구분, `IOHIDDeviceGetService` -> `IORegistryEntryGetRegistryEntryID`. 연결·해제 콜백으로 갱신. 독점 옵션 없음. Open 결과가 0xe00002c5면 Karabiner Modify events 안내를 device 로그로 남김(코드 있음, 아래 Open 결과 참고).
  - `EventSuppressor.swift`: 활성(.defaultTap) CGEventTap(keyDown/keyUp/flagsChanged). 비공개 심볼 2개는 이 파일 안에서만 dlsym(RTLD_DEFAULT)으로 찾고, 없으면 탭을 만들지 않으며 status `.symbolsMissing`. IOHID 이벤트 복사본(+1)은 `Unmanaged<AnyObject>.release()`로 해제. tapDisabledByTimeout/UserInput은 tapEnable로 다시 켜고 warning 로그. stop()은 탭 비활성화, run loop source 제거, CFMachPort invalidate, refcon release. 알 수 없는 sender(0 또는 IOHID 이벤트 없음)로 통과한 개수를 세어 stop 때 로그(7장).
  - `InputAccess.swift`: IOHIDCheckAccess(ListenEvent)와 CGPreflightListenEventAccess 조회(요청은 하지 않음).
  - 단위 테스트 `SuppressionPolicyTests`(Swift Testing): sender 0, IOHID 이벤트 없음, 불일치, A 일치, B 일치, 장치 ID 없음, 한쪽 인터페이스만 있음, store 추가·제거. 값은 기호적 정수.
- 앱: `Clasp/Domain/KeypadInputModel.swift`(@MainActor @Observable)가 finder와 suppressor를 소유. 메뉴에 키패드 찾음 여부, A/B registry ID(16진), 차단 상태 문구(동작 중 / 손쉬운 사용 권한 없음(탭 생성 실패) / 이벤트 탭 생성 실패 / 비공개 심볼 없음 / 꺼짐), "입력 차단" 토글(기본 켬, 저장 안 함), "진단 로그" 토글(기본 끔). 메뉴를 열 때(`NSMenu.didBeginTrackingNotification`) 장치 ID·권한·탭 상태를 다시 읽고, 차단이 켜져 있는데 탭이 없으면 탭 생성을 다시 시도한다(폴링 없음). 종료 알림(`willTerminateNotification`)을 `addObserver(forName:object:queue: .main)` 블록(MainActor.assumeIsolated)으로 동기 처리해 탭과 IOHIDManager를 정리(async 시퀀스는 종료 직전에 실행되지 않아 P1-review-1에서 수정, `quit app` 후 "이벤트 탭 중지"·"KeypadFinder 중지" 로그 확인).
- 진단 로그 한 줄(input, info): `key type keyCode sender A.device A.events B.device B.events matchA matchB(none|device|eventService) action=drop|pass`. 메뉴도 A/B 장치 ID와 이벤트 서비스 ID를 표시.
- docs/gates/P1-result.md 양식 작성.

### 확인한 것 (실행 결과, 키는 누르지 못함)
- 빌드·테스트: CLAUDE.md의 명령 둘 다 성공, Swift 6 경고 없음(AppIntents 메타데이터 추출 건너뜀 메시지만 있음).
- 키패드가 연결된 상태로 앱을 실행: 장치 연결 콜백으로 interface=B registryID=0x100003768, interface=A registryID=0x100003769를 얻음(이번 연결 기준, 재연결하면 바뀔 수 있음).
- **IOHIDManagerOpen 필요 여부: 필요 없음.** Open을 호출하지 않아도 매칭 콜백으로 A·B 모두 열거되고 registry ID를 얻음. P1은 입력 리포트를 읽지 않으므로 앱은 Open을 호출하지 않는다(`KeypadFinder(openManager: false)`). Open을 호출한 실행도 성공(0x00000000, Karabiner 영향 없는 상태)이었고 열거 결과는 같음. P2에서 B의 입력 리포트를 받으려면 Open이 필요할 것이므로 그때 Karabiner Modify events 안내(코드는 있음)가 의미를 가짐. 0xe00002c5 경로 자체는 이번에 재현하지 못함(Karabiner 설정을 바꾸지 않음).
- **탭 위치: cghidEventTap.** 근거: (1) 키보드 이벤트가 HID 시스템에서 CGEvent로 만들어지는 가장 앞 지점이라 원래 IOHIDEvent(sender ID 포함)가 붙어 있을 가능성이 가장 높고, (2) 여기서 버리면 세션 이후의 모든 소비자(앱, 다른 세션 탭)에 안 보임. 확인: root 없이, 손쉬운 사용 권한만으로 `.defaultTap` 생성에 성공(cgSessionEventTap도 성공). 단 sender ID가 실제로 유지되는지는 키를 눌러 봐야 알 수 있어 미확인(관문 항목 1). 0이면 cgSessionEventTap(`EventSuppressor.init(location: .session)`)으로 바꿔 비교한다.
- **권한 실행 결과**(이 Mac, 이미 권한을 준 상태의 실행): 손쉬운 사용 AXIsProcessTrusted=true, IOHIDCheckAccess(ListenEvent)=0(granted), CGPreflightListenEventAccess=true, 탭 생성 성공. 화면은 보지 못해 프롬프트가 떴는지는 모름. 입력 모니터링을 별도로 요청해야 하는지는 이 Mac이 이미 granted 상태라 판단할 수 없음(TCC를 초기화하지 않았다). 그래서 메뉴에 입력 모니터링 요청 항목은 두지 않았고 상태만 로그(input)로 남긴다. 권한 없음(탭 생성 실패) 경로의 메뉴 문구는 코드로만 확인.
- 동시성: IOHIDManager와 탭의 run loop source를 모두 메인 런루프(common modes)에 등록하므로 콜백은 메인 스레드에서 불린다. 그래도 콜백이 만지는 공유 상태(registry ID, 진단 플래그, 카운터, 탭 포트)는 전부 Mutex(Synchronization)로 보호하고 콜백은 `@MainActor` 타입을 건드리지 않는다. 생명주기(start/stop)는 `@MainActor`. 콜백 refcon은 `Unmanaged.passRetained`로 넘기고 stop에서 release(탭 생성 실패 때도 release).

### 설계와 달라진 점
- **sender 대조 대상을 인터페이스 하위의 IOHIDEventService로 변경**(P1 관문 관찰 + 사용자 결정). 설계 D1 문구는 "IOHIDManager로 열거한 장치에서 registry ID"인데, 관문에서 키패드 키 이벤트의 sender=0x100003774(0 아님)가 A 장치 서비스(AppleUserHIDDevice 0x100003769)·B(0x100003768)와 불일치해 전부 통과했다. ioreg 구조: AppleUserHIDDevice(A) -> IOHIDInterface(0x100003773) -> AppleUserHIDEventService(0x100003774, Product "SayoDevice 6x4F", PrimaryUsage 6). 즉 sender는 인터페이스 아래 IOHIDEventService의 ID다(Mac 키보드 sender=0x100001c0c는 다름). 사용자가 A·B 각 장치 서비스 하위의 IOHIDEventService ID를 대조하도록 결정했다. 구현: 장치 매칭 시 `IORegistryEntryCreateIterator(kIOServicePlane, recursively)`로 `IOObjectConformsTo(entry, "IOHIDEventService")`인 항목의 registry ID를 모아 인터페이스별로 저장(여러 개 가능). 버리는 조건은 sender가 0이 아니고 A·B의 이벤트 서비스 ID 또는 장치 ID와 같을 때(장치 ID 일치도 유지, 로그의 matchA/matchB가 none/device/eventService로 구분). 0·nil 통과, ID 없음이면 전부 통과는 그대로.
- 핫플러그 타이밍: 장치 매칭 콜백 때 이벤트 서비스가 아직 없을 수 있어, `IOServiceAddMatchingNotification(kIOFirstMatchNotification, IOHIDEventService)`을 메인 런루프에 등록하고 새 서비스가 나타날 때마다 저장된 장치들의 이벤트 서비스 ID를 다시 계산한다(폴링 없음). 알림 포트·이터레이터는 stop에서 해제. 확인: 이미 연결된 상태에서 시작한 실행에서 A 이벤트 서비스 0x100003774(ioreg와 일치), B 0x100003776(ioreg에 존재)이 연결 로그에 나옴. 핫플러그 경로는 실행으로 확인하지 못함(코드만).
- 앱 타깃이 ClaspDevice를 **정적 링크**한다(framework 타깃에 MACH_O_TYPE=staticlib). 이유: 새 프로젝트 형식(project.xcproj)에서 "Embed Frameworks" 복사 단계를 만드는 방법을 알아내지 못했다(build-phases에 `{ "kind": "copy", ... }`는 파싱되지만 destination 키 이름을 몰라 복사가 일어나지 않음, 문서 없음). 동적 프레임워크로 링크만 하면 실행 시 로드 실패라 정적 프레임워크로 바꿨다. P0 판단(별도 모듈, 기본 격리 없음, 테스트 용이성)은 그대로 유지된다. 동적 임베드를 원하면 Xcode UI에서 Clasp 타깃 > General > Frameworks에 "Embed & Sign"을 지정하고 MACH_O_TYPE을 되돌리면 된다. 사용자 확인 필요.
- 설계 7장 "HID 열기 실패 0xe00002c5 안내"는 P1에서 Open을 호출하지 않아 앱에서는 실행되지 않는다(코드는 KeypadFinder에 있음).

### 사용자 확인 필요 항목
- docs/gates/P1-result.md의 5개 항목(키패드 sender ID 0 여부, A/B 일치, Mac 키보드 sender ID, 새어 나온 키, 권한 흐름).
- 정적 링크로 바꾼 것에 대한 판단(위).
- 메뉴를 열 때 장치 ID·차단 상태가 갱신되는지, "손쉬운 사용" 권한을 빼고 켠 상태의 문구.
- 진단 로그는 입력 차단이 켜져 있을 때만 남는다(꺼지면 탭이 없음. 진단 전용 listenOnly 탭은 만들지 않았다).

### 다음 단계로 넘길 것
- 관문에서 sender ID가 0이거나 A·B와 일치하지 않으면 탭 위치를 session으로 바꿔 비교, 그래도 안 되면 D1 폴백(seize + root 헬퍼)으로 전환하고 5장 재설계.
- KeypadFinder는 임시 코드(P3 DeviceCatalog로 교체). 장치 선택(D11)은 아직 없고 VID/PID 고정.
- KeypadInputModel은 Clasp/Domain의 임시 모델(P6 Coordinator에서 대체될 수 있음).
- P2에서 B의 입력 리포트 수신 시 IOHIDManagerOpen이 필요하며 0xe00002c5 안내 경로가 실제로 쓰임.

### 검증 결과
- 2026-11-24 P1-review-1: 수정 필요(주요 1: 종료 알림을 async 시퀀스로 받아 해제 코드가 실행되지 않음). 44f1ad1에서 고침
- 2026-11-24 P1-review-2: 통과. 종료 시 "이벤트 탭 중지", "KeypadFinder 중지" 로그 확인
- 메인 세션 실행 확인: cghidEventTap 생성, A=0x100003769 / B=0x100003768 열거, 빌드·테스트 성공(테스트 9개)
- 키를 실제로 눌러 본 확인(sender ID, 차단, 새는 키)은 관문 docs/gates/P1-result.md에서 한다
- 경미: ClaspDevice 정적 링크(MACH_O_TYPE=staticlib)는 그대로 둔다. P1-result.md에 6절(차단 끔·종료 후 입력)을 추가했다
- 2026-11-24 관문 1차 확인: 입력 차단을 켜도 24키가 입력됨. 키패드 sender가 인터페이스 하위 IOHIDEventService ID였음 → 사용자 결정으로 대조 대상 변경(d681250)
- 2026-11-24 P1-review-3: 통과. A eventServices=0x100003774, B=0x100003776가 ioreg와 같음. 태그 P1-pass를 이 커밋으로 옮김
- 2026-11-24 관문 2차 확인: 통과(사용자 확인 1~3 정상). 키패드 sender=0x100003774(A의 IOHIDEventService)로 모두 drop, Mac 키보드 0x100001c0c는 pass. 자세한 내용은 docs/gates/P1-result.md
- 2026-11-24 사용자 확인 4·6 완료: D1은 CGEventTap 방식으로 확정(대조 대상은 IOHIDEventService). P1 관문 종료

## P1b D2 확인: 뒤에 있는 앱으로 동작 보내기

### 시작 커밋
2e4e5e2

### 한 일
- 파일(앱 타깃 Clasp/Domain, UI):
  - `KeystrokePlan.swift`: `KeyModifier`, `KeyCombo`, `KeystrokePlanner.plan`(순수), `KeyCodeTable`(영문자 a-z, 숫자 0-9의 kVK_ANSI_*).
  - `MenuNavigation.swift`: `MenuNavigator` 프로토콜(추상 메뉴 트리), `MenuPathResolver.resolve`, `MenuLookupError`, `MenuDumper`(들여쓰기 줄 목록).
  - `P1bActionExecutor.swift`: "P1b 시험용, P6에서 ActionExecutor로 발전" 주석. `ActionResult`/`ActionFailure`(종류·메시지·위치), `P1bActionExecutor`(execute, dumpMenu), `AXMenuNavigator`(AX 구현).
  - `P1bTestConfig.swift`: `p1b-test.json` Codable 모델과 저장소(없으면 예시 생성).
  - `P1bTestModel.swift`(@MainActor @Observable), `UI/P1bTestMenu.swift`: 메뉴바 "P1b 시험" 하위 메뉴(마지막 결과 줄, 항목별 "즉시 실행"/"3초 뒤 실행", "메뉴 구조 덤프" 앱 목록, "설정 파일을 Finder에서 보기"). `ClaspApp`/`MenuBarContent`에 연결.
  - 테스트 타깃 `ClaspTests`(새로 추가, 앱 호스트) + `KeystrokePlanTests`, `MenuPathResolverTests`. 공유 스킴 Clasp의 Testables에 추가.
- 첫 번째 인스턴스 기준: 종료 중(isTerminated) 제외 후 launchDate가 가장 이른 것, launchDate가 없거나 같으면 배열 순서가 앞인 것. 근거: `runningApplications(withBundleIdentifier:)`의 배열 순서가 문서화돼 있지 않아 "먼저 실행된 인스턴스"를 명시 기준으로 삼았다. 실행 중이 아니면 "실행 중 아님" 실패(앱 실행 안 함).
- 이벤트 소스: `CGEventSource(stateID: .privateState)`. 근거: 실제 키보드의 수정키 상태(hidSystemState)와 섞이지 않고, 보낸 이벤트가 시스템 전역 키 상태를 바꾸지 않는다. 플래그는 이벤트마다 직접 넣는다. 대상 PID로 `postToPid`.
- 수정키 순서: 수정키 다운(⌘ ⌥ ⇧ ⌃ 고정 순서, 입력 순서 무관, 중복 제거; 이벤트마다 누적 플래그) -> 주 키 다운(전체 플래그) -> 주 키 업(전체 플래그) -> 수정키 업(역순, 플래그가 하나씩 줄어듦). 수정키 이벤트는 실제 하드웨어처럼 type을 flagsChanged로 바꿔 보낸다(왼쪽 수정키 키코드 55/58/56/59). flagsChanged로 바꾸는 것이 수신 앱에서 필요한지/해로운지는 [미확인].
- 키 이름 표는 영문자·숫자뿐. kVK_ANSI_*는 자판 위치 기준이라 QWERTY가 아닌 자판 배열에서 같은 글자가 나오는지는 [미확인].
- 메뉴 탐색: AXUIElementCreateApplication(pid) -> kAXMenuBarAttribute -> AXMenuBarItem 제목 일치 -> 자식 중 AXMenu -> 자식 AXMenuItem 제목 일치 -> ... 마지막에 kAXPressAction. 제목은 정확히 일치(공백·"…" 정규화 없음). 오류 형식(`MenuLookupError.message`, 로그·마지막 결과에 그대로 표시):
  - 못 찾음: `N번째 단계 "제목" 없음. 보이는 항목: [a, b, c]` (N은 1부터, 구분선 제외)
  - 비활성(중간·마지막 모두, 누르지 않음): `N번째 단계 "제목" 비활성`
  - AX 오류: `N번째 단계 "제목" AX 오류 <AXError 코드> (속성 <속성명>)`, AXPress 실패는 `AXPress AX 오류 <코드>`
  - 결과 한 줄: `실패 - <종류> (<N번째 단계>): <메시지>`. 종류: 손쉬운 사용 권한 없음 / 실행 중 아님 / 잘못된 동작 설정 / 이벤트 생성 실패 / 메뉴 항목 없음 / 메뉴 항목 비활성 / AX 오류.
- AX 타임아웃: 앱 요소와 거기서 꺼낸 모든 자식 요소에 `AXUIElementSetMessagingTimeout` 2초. 파생 요소에 앱 요소 설정이 상속되는지 확인하지 못해 각각 설정했다.
- 스레드: 메뉴 탐색·덤프는 물론 키 전송도 `@concurrent` 함수 안에서 실행해 메인 스레드를 막지 않는다(AX는 응답 없는 앱에서 타임아웃까지 블록될 수 있고 메뉴 덤프는 수백 번 IPC). AXUIElement는 그 함수 안에서만 만들고 쓰며 Sendable 값(ActionResult)만 돌려준다. UI 갱신은 @MainActor 모델에서.
- 활성화 금지: activate, open, NSWorkspace 실행, AXRaise, kAXFrontmost 설정 코드 없음(grep으로 확인). 예외는 "설정 파일을 Finder에서 보기"의 `activateFileViewerSelecting`(Finder용, 대상 앱 아님).
- 손쉬운 사용 권한 없음(AXIsProcessTrusted false)이면 이벤트·AX 모두 보내지 않고 "손쉬운 사용 권한 없음" 실패. 코드로만 확인(이 Mac은 이미 허용).
- 로그(action): `동작 이름= 종류= bundleId= pid= 결과=`(성공 info, 실패 error, privacy .public), 메뉴 덤프는 `메뉴 <들여쓴 제목> [비활성] [단축키]` 줄.
- 시험 설정 파일 `~/Library/Application Support/Clasp/p1b-test.json`: `{"items":[{"name","bundleId","kind":"keystroke|menu","keyCombo":{"key","modifiers":[...]},"menuPath":[...]}]}`. 수정키 이름은 cmd/option/shift/control(별칭 command, opt, alt, ctrl). 없으면 예시 4개(Logic Pro ⌘B, Logic Pro ⌥⌘E, Lightroom Classic ⌘⇧E, Lightroom Classic 메뉴 `["File","Export with Preset","<프리셋명>"]`) 생성. 메뉴를 열 때마다 다시 읽고, 파싱 오류는 "마지막 결과" 줄과 error 로그에 표시.
- bundleId 확인(mdls와 Info.plist CFBundleIdentifier 둘 다): Logic Pro 13.0 = `com.apple.logic10`, Lightroom Classic 16.0.1 = `com.adobe.LightroomClassicCC7`. 둘 다 /Applications에 설치돼 있고 지시한 값과 같다.
- 메뉴 이름 언어는 [미확인]: 이 Mac의 시스템 언어는 ko-KR이고 Lightroom Classic 번들에 ko.lproj가 있어 메뉴가 한국어일 수 있다(Finder 덤프는 한국어로 나왔다). 예시의 "File", "Export with Preset"이 안 맞으면 못 찾음 오류의 "보이는 항목" 목록으로 실제 이름을 확인한다.
- 테스트 방식 판단: 앱 타깃 호스트 테스트 타깃 `ClaspTests`를 추가했다(ClaspDevice로 옮기지 않음). 근거: 시험 코드는 P6 ActionExecutor의 바탕으로 앱 타깃 Domain에 두기로 했고, 순수 부분(키 조합 -> 이벤트 순서, 메뉴 경로 탐색·덤프를 추상 트리에 대해)은 AX 없이 검증할 수 있다. 테스트 데이터에 장치 바이트 없음(키코드는 시스템 상수, 메뉴는 가짜 트리). 호스트 테스트라 `xcodebuild test`가 Clasp 앱을 띄우며 이때 p1b-test.json도 생성된다. 새 프로젝트 형식에서 테스트 타깃 추가는 ClaspDeviceTests 항목을 본떠 TEST_HOST/BUNDLE_LOADER를 지정했다.
- 빌드·테스트 성공(테스트 26개: 기존 10 + 신규 16, 신규 중 KeystrokePlan 6, MenuPathResolver 10). Swift 6 경고 없음(AppIntents 메타데이터 건너뜀 메시지 제외).
- 실행 확인: 앱을 실행해 p1b-test.json 생성 확인(내용 예시 4개). System Events(osascript)로 메뉴를 눌러 "메뉴 구조 덤프 > Finder"를 실행해 action 로그에 `메뉴 덤프 시작 bundleId=com.apple.finder 줄=298`과 한국어 메뉴 트리(Apple > 최근 사용 항목 ... 하위 메뉴, 구분선 `---`, `[비활성]`)가 남는 것을 확인. "Logic Pro ⌘B > 즉시 실행"을 눌러 Logic Pro 미실행 상태에서 `실패 - 실행 중 아님` 결과와 로그를 확인. 확인 후 앱 종료. 못 한 것: Logic Pro·Lightroom Classic 실행 상태의 키 조합·메뉴 실행(앱을 실행하지 않았다, 관문 항목), 단축키 문자 표기(`[⌘W]` 등) 실제 앱 확인은 로그에서 일부만 확인, 손쉬운 사용 권한 없음 경로, 3초 뒤 실행.

### 설계와 달라진 점
- 없음. 설계 D2·5.3·7장대로 구현. 추가한 것: 앱 타깃 테스트 타깃 `ClaspTests`(위 판단), 수정키를 flagsChanged로 보내는 선택(설계에 규정 없음).

### 사용자 확인 필요 항목
- docs/gates/P1b-result.md: 앱 × 시험 항목 × 앞/뒤 표(동작 실행됨 O/X, 앱이 앞으로 나옴 O/X), 앱별 메뉴 언어, Lightroom Classic File / Export with Preset 실제 이름(메뉴 덤프), 비고.
- 시험 전에 p1b-test.json의 `<프리셋명>`을 실제 프리셋 이름으로 고칠 것. 메뉴가 한국어면 경로도 한국어로.
- 새 ClaspTests 타깃과 스킴 변경 승인.
- 빌드 후 손쉬운 사용 권한이 유지되는지(서명 동일 여부).

### 다음 단계로 넘길 것
- 관문 결과에서 안 되는 동작이 있으면 그 처리 방식을 이 단계에서 다시 정한다(10장 P1b 행). 키 조합이 뒤에 있는 앱에 안 들어가면 menu 동작 우선 등으로 설계 5.3 수정.
- P6 ActionExecutor로 발전시킬 때: keySequence(지연 포함), 설정 파일(config.json)로 통합, 실패 알림(D13/7장), 같은 bundleId 첫 인스턴스 기준 유지, 자판 배열 의존 해결(키 이름 표 확장 포함).
- 메뉴 탐색의 제목 일치는 정확 일치. 다국어·동적 메뉴(Lightroom 프리셋) 대응은 관문 결과를 보고 결정.

### 검증 결과
- 2026-11-24 첫 구현 시도는 서브에이전트 호출이 중간에 끊겼다. 사용자 결정으로 남은 변경을 지우고 처음부터 다시 구현(0463546)
- 2026-11-24 P1b-review-1: 통과. 차단·주요 없음, 경미 3건(ClaspTests 앱 호스트, 메뉴 언어, 수정키 flagsChanged). 빌드·테스트 26개 성공
- 뒤에 있는 앱으로 동작이 실제로 가는지, 앱이 앞으로 나오지 않는지는 관문 docs/gates/P1b-result.md에서 확인한다

## P2 FrameCodec

### 시작 커밋
8b8d172

### 한 일
- `ClaspDevice/SayoDevice6x4F/FrameCodec.swift`: 순수 Swift 코덱. 인덱스 기준(reportID 제외 63바이트 [0]부터)을 파일 상단 주석에 적고, 인덱스는 `FrameIndex`, 상수는 `FrameConstant` 한 곳에 모음. `FrameCodec`: 체크섬 계산·검증(F5), 읽기 요청 생성(F4), `3c` 응답 파싱(길이·[0]·[3]·체크섬 검사), LED [27][28][29] 패치와 체크섬 재계산(섹션 0x11 아니면 오류), 키 매핑 [28] usage 읽기(섹션 0x10 아니면 오류, 쓰기 없음), Save 프레임 상수·Save 응답 판별(F8), 제품명 읽기 요청 상수(F11), 에코 비교, 입력 버퍼 64바이트에서 reportID를 떼는 `stripReportID`.
- `ClaspDeviceTests/FrameCodecTests.swift`: Swift Testing 15개. 각 테스트 위에 출처 주석. hidprobe2의 seal()·읽기 요청·Save 구성을 테스트 안에 그대로 옮겨 비교.
- `stripReportID`는 두기로 판단(입력 콜백 버퍼 규칙이 사전 확인 3-1에 기록돼 있고 순수 함수). reportID를 붙이는 쪽은 P3.
- 빌드·테스트 성공(`xcodebuild ... test`). Swift 6 경고 없음(AppIntents 메타데이터 건너뜀 메시지 제외).

### 기능별 테스트 근거
| 기능 | 상태 | 출처 |
|---|---|---|
| 체크섬 계산(Save 프레임) | 테스트 있음 | 사전 확인 2-4 `12 ca 84 ...`의 ca 84를 규칙이 재현 |
| 체크섬 계산(제품명 요청) | 테스트 있음 | 2-5 `12 26 1e 04 0c 01`의 26 1e를 재현 |
| 체크섬 = hidprobe2 seal() | 테스트 있음 | hidprobe2.swift seal(), 입력은 읽기 요청 48종(섹션 0x10/0x11 x Key ID 0~23)·Save·제품명 요청 |
| 체크섬 검증 함수 | 테스트 있음(기록된 프레임, 한 바이트 변조) | 2-4, hidprobe2 |
| 읽기 요청 | 테스트 있음 | 2-2·2-3, hidprobe2 readKey/readSec와 바이트 일치 |
| Save 프레임 | 테스트 있음 | 2-4, hidprobe2 ledsave |
| 제품명 읽기 요청 | 테스트 있음 | 2-5 (4) |
| 에코 비교 | 테스트 있음(Save 프레임으로 같음/다름) | 2-5 (1), hidprobe2 `inbox.contains(f)` |
| 입력 버퍼 reportID 제거 | 테스트 있음 | 3-1 "첫 바이트 reportID(0x21), 총 64바이트" |
| 응답 파싱(오류 경로: 길이·헤더·[3]) | 테스트 있음 | F4, 설계 7장. 입력은 기록된 요청·Save 프레임 변형 |
| LED 패치 섹션 오류 / 키 usage 섹션 오류 | 테스트 있음 | 2-2·2-3의 섹션 값 |
| 응답 파싱 성공 경로 | 테스트 데이터 없음 | `3c` 응답 63바이트 전체가 문서에 없음(요약 `…`만 있음) |
| LED R,G,B 패치(바뀌는 바이트 [27]~[29]만) | 테스트 데이터 없음 | LED 프레임 63바이트 전체 미기록. [8]~[10], [15]~[23] 등 불명. 기록된 체크섬 `6a e0`·`6b de`는 0 채움 재구성과 맞지 않음(내가 계산한 값은 다름)이라 지어내지 않음 |
| 키 매핑 [28] usage 읽기 성공 경로 | 테스트 데이터 없음 | 키 매핑 응답 63바이트 전체 미기록(Key ID 20 응답은 `…`로 생략, [21][22][24]~[26][37]~ 불명) |
| Save 응답 판별 양성 | 테스트 데이터 없음 | 응답 앞 8바이트만 기록, 뒤 55바이트 미기록. 음성(Save 요청은 응답 아님)만 있음 |
| 제품명 응답 파싱 | 테스트 데이터 없음 | 응답 프레임 미기록. 음성 테스트만 |

### 설계와 달라진 점
- 없음. 설계 3장 F4~F8·F11, 6.6대로 구현.
- 제품명 응답은 문자열의 시작 인덱스·길이 필드 배치가 문서에 없어 위치를 가정하지 않고, 프레임 안 어디든 UTF-16LE 바이트열이 들어 있는지만 보는 `containsProductName`으로 구현(F11 문구 "응답에 UTF-16LE로 ... 들어 있다"와 같은 수준).
- Save 응답 판별은 앞 6바이트 `12 32 12 04 00 0d`만 본다(2-4·2-5 기록. hidprobe2 출력은 8바이트 `... 00 00`).

### 사용자 확인 필요 항목
- 없음(순수 코드). 응답 프레임 전체 바이트가 필요하면 P3에서 장치로 읽은 실제 응답을 덤프해 테스트 데이터로 추가할지 결정 필요(아래).
- [미확인] 제품명 응답 안 문자열 시작 인덱스와 길이 필드, `3c` 응답 중 LED/키 매핑 [7]~[26] 등의 의미, 응답 체크섬이 모든 `3c` 응답에서 맞는지(문서는 204개 프레임 일치로 기록, 코드는 이를 전제로 응답 파싱에서 체크섬 불일치를 오류로 처리).

### 다음 단계로 넘길 것
- P3: reportID 0x21을 붙여 보내는 전송 계층, 직렬 큐, 에코 타임아웃·재시도(6.6). 첫 실제 응답(키 매핑·LED·제품명·Save)을 덤프해 테스트 데이터 없음 항목의 63바이트 프레임을 확보하면 성공 경로 테스트를 추가한다.
- 응답 체크섬 검증이 실제 장치 응답에서 실패하면 `parseConfigResponse`의 검사를 재검토.

### 검증 결과
- 2026-11-25 P2-review-1: 통과. 차단·주요 없음, 경미 2건(LED 패치 범위 단위 테스트 없음, 응답 체크섬 검사는 P3에서 다시 확인)
- 메인 세션 확인: 테스트 41개 통과. 무작위 프레임 10만 개로 seal()과 일치, 패치 대상 밖 바이트 변경 없음. 기록된 체크섬 차이(6a e0 → 6b de) 재현

## P3 HIDTransport, DeviceCatalog, SayoDevice6x4F

### 시작 커밋
0509a09

### P2에서 넘겨받은 것
- LED 패치 범위를 검사하는 단위 테스트 없음 → 실제 응답 63바이트를 받아 문서에 기록한 뒤 테스트 추가
- 응답 체크섬 불일치를 오류로 처리 → 실제 장치 응답에서도 맞는지 확인

### 한 일
- **HIDTransport**(`ClaspDevice/HIDTransport.swift`): `HIDTransport`(IOHIDManager, 모든 HID 장치 매칭, 매니저는 열지 않음, 독점 없음, 연결·해제·IOHIDEventService 등장 콜백)와 `HIDChannel`(선택 인터페이스 B를 `IOHIDDeviceOpen`으로 열어 입력 리포트 reportID 0x21 버퍼 64바이트 → `FrameCodec.stripReportID`, `SetReport(output, 0x21, 0x21 + 63바이트)`). 열기 실패 0xe00002c5는 Karabiner Modify events 안내를 device 로그와 메뉴 상태 문구로 낸다(재현은 못 함).
- **직렬 큐 구조**: `HIDChannel.serial { io in ... }`가 FIFO 비동기 락(메인 액터, 대기자 continuation 큐)으로 한 번에 한 블록만 실행한다. 읽기-수정-쓰기 전체가 한 블록이라 사이에 다른 쓰기가 끼지 않는다. 쓰기·요청은 `Exchange.request`로만 나간다.
- **응답 대응**: 요청마다 `FrameMatch` 조건 하나를 pending으로 두고(전송 전에 둠) 입력 프레임이 조건에 맞으면 그 요청에 돌려준다. 조건은 `ResponseMatch`(순수 함수): 읽기 응답은 [0]=0x12, [3]=0x3c, 섹션 [5], Key ID [6] 일치(체크섬은 대응 단계에서 안 보고 parseConfigResponse가 검증), 쓰기는 에코(보낸 63바이트와 동일), 제품명은 [0]=0x12 + UTF-16LE 제품명 포함. 맞지 않거나 대기자가 없을 때 온 프레임은 `onUnsolicited`로 넘긴다(P4 InputParser가 쓸 자리, 지금은 버림, 로그 없음).
- **타임아웃 300ms**(`HIDChannel.defaultTimeout`). 근거: 사전 확인 캡처의 응답 17~58ms의 약 5배, 이번 앱 실측 1~44ms(요청 28건, 2회 실행, 시간 초과 0). 채널이 응답 시간 최소·최대와 시간 초과 수를 집계해 연결 완료 로그에 남긴다. 값은 P4 이후 실사용에서 조정 가능.
- **DeviceCatalog**(`DeviceCatalog.swift`, 순수 로직은 `DeviceModels.swift`): `HIDInterfaceInfo`, `DeviceIdentity`(D11 match), `PhysicalDevice`, `DeviceGrouping`, `DeviceMatching`. 선택 장치의 키보드 인터페이스(0x01/6) = A, 벤더 인터페이스(0xFF00 이상) = B로 보고 장치 ID와 IOHIDEventService ID를 `KeypadIDStore`(EventSuppressor가 읽음)에 넣는다. 선택 장치가 없거나 해제되면 비운다. 연결·해제·이벤트 서비스 등장 때마다 다시 계산한다.
- **묶음 기준과 실제 값**: 1순위 조상 `IOUSBHostDevice`의 registry ID(IOHIDDevice 서비스에서 `IORegistryEntryGetParentEntry`로 최대 8단계 위), 없으면 VID+PID+LocationID, 그것도 없으면 인터페이스 단독. 근거: USB 장치 하나 아래 `IOUSBHostInterface@0/@1`이 각각 AppleUserHIDDevice를 갖는 구조(ioreg 확인)라 두 인터페이스가 같은 IOUSBHostDevice로 확실히 묶이고, 같은 VID/PID의 장치 두 대도 서로 다른 IOUSBHostDevice라 구분된다. LocationID는 USB가 아닌 연결(Bluetooth 등)에서 쓰는 2순위. 이 Mac의 실제 값(device 로그): 6x4F 묶음 기준 `IOUSBHostDevice 0x100002d5a`, A(0x01/6) 장치 0x100002d64 이벤트 0x100002d70, B(0xFF00/1) 장치 0x100002d65 이벤트 0x100002d72, LocationID 0x20100000(두 인터페이스 같음). Magic Keyboard(Bluetooth)는 IOUSBHostDevice가 없어 `VID 0x4c PID 0x321 LocationID 0x7b1a3de3` 기준으로 4개 인터페이스가 묶였다(기본 필터를 통과해 후보에 보인다).
- **기본 필터와 식별 정보**: 키보드 인터페이스 + usage page 0xFF00 이상 인터페이스를 함께 가진 장치만 후보(`isDefaultCandidate`). 식별 정보는 VID, PID, 제조사, 제품명, 시리얼(미보고면 nil). 대조(D11): 저장된 match에 시리얼이 있으면 VID+PID+시리얼, 없으면 VID+PID+제품명. 일치 장치가 2대 이상이면 먼저 인식된(`sequence`가 작은) 1대를 쓰고 `matchCount>1` 경고(device 로그, 메뉴).
- **시리얼 보고 여부(설계 9장 미확인 항목): 보고한다.** IOHIDDevice SerialNumber 속성이 `0379D03475183D41520000000000`(IOUSBHostDevice의 USB Serial Number와 같은 값). 두 인터페이스 모두 같은 값. 그래서 임시 선택 장치의 match에 시리얼이 들어간다.
- **설정 파일**(`Clasp/Domain/ConfigStore.swift`): 설계 6.1 경로 그대로 `~/Library/Application Support/Clasp/config.json`. `activeDeviceId`, `devices[].id/driver/match`(vendorId, productId, manufacturer, product, serial 또는 null)만 읽고 쓴다. 나중에 추가될 필드(keys, bindings, led, ui, pause 등)는 **지우지 않는다**: 파일 전체를 JSON 트리(`JSONValue`)로 읽어 보관하고 P3가 아는 필드만 바꿔 다시 쓴다(같은 id의 기존 장치 항목은 driver/match만 덮어씀). 파일이 깨져 있으면 덮어쓰지 않고 오류를 메뉴에 표시한다. 선택된 장치가 없으면 VID/PID가 0x8089/0x0008인 장치를 `dev-1`로 저장한다(`pickDefaultDeviceIfNeeded`, "P7c에서 장치 선택 화면으로 대체" 주석). 이번 실행 결과 파일: activeDeviceId `dev-1`, driver `sayodevice-6x4f`, match {vendorId 32905, productId 8, manufacturer SayoDevice, product SayoDevice 6x4F, serial 0379D03475183D41520000000000}, schemaVersion 1. 키는 정렬해 pretty-print.
- **KeypadDevice / SayoDevice6x4F**(`KeypadDevice.swift`, `SayoDevice6x4F/SayoDevice6x4F.swift`): 프로토콜은 keyCount, state, ledState, writeWarning, connect/disconnect/setLED(키 이벤트 스트림은 P4). 드라이버는 연결 시 열기 → 제품명 요청(F11, 선택 장치에만) → 24키 LED 프레임 읽기를 보관해 LED 쓰기의 바탕으로 쓴다. `setLED`: 보관 프레임(없으면 읽기) → `FrameCodec.patchLED` → 쓰기 → 에코 확인, 에코 없으면 1회 재시도, 그래도 없으면 `echoMissing`을 던지고 `writeWarning`을 세워 메뉴에 경고(보관 프레임은 버려 다음에 다시 읽음). Save는 보내지 않는다(D4). ledState는 쓴 값만 담고 연결·해제 시 비운다(P5 수정: 읽은 프레임은 ledFrames에만 보관). 응답 체크섬 불일치는 `invalidResponse` 오류로 처리하고 원본 바이트를 device 로그에 남긴다. 제품명 응답이 없으면 `.noResponse`로 두고 LED 읽기·쓰기는 하지 않는다(경고를 보고 그래도 쓸지 정하는 화면은 P7c).
- **KeypadFinder 삭제**: DeviceCatalog로 대체. `KeypadIDStore`는 add/remove/setEventServices 대신 `set(_:)`(선택 장치 전체 교체)로 단순화(`SuppressionPolicy` 판정 로직은 그대로, store 테스트 한 건 교체). EventSuppressor는 변경 없음.
- **이벤트 서비스 ID(D1, F12)**: 선택 장치 인터페이스 아래 IOHIDEventService ID를 EventSuppressor의 store에 넣는다(장치 서비스 ID가 아님). 이번 실행: A 0x100002d70, B 0x100002d72. 연결 때마다 새로 찾고 해제 때 지운다. 핫플러그 때 이벤트 서비스가 늦게 붙는 경우는 `IOServiceAddMatchingNotification`(IOHIDEventService)으로 다시 계산한다(P1 방식을 HIDTransport로 옮김).
- **잠자기·재연결 판단**: 연결·해제는 매칭·제거 콜백만으로 갱신된다(깨어난 뒤 장치가 다시 매칭되면 같은 경로). 추가로 `NSWorkspace.didWakeNotification`을 받으면 선택 장치의 이벤트 서비스 ID를 한 번 다시 확인하고(`rescanSelected`, 바뀌면 갱신) 로그를 남기는 안전망을 뒀다(폴링 없음). 실제 잠자기·재연결·재시동은 시험하지 못했다(아래 사용자 확인).
- **메뉴바 진단**(`Clasp/UI/DeviceDiagnosticsMenu.swift`, MenuBarContent에서 호출): 선택 장치 요약·연결 상태·응답 확인 결과·경고(같은 식별 정보 2대 이상, 쓰기 실패, 설정 파일 오류, 0xe00002c5 안내), "장치 정보" 하위 메뉴(후보마다 제품명/제조사/VID/PID/시리얼 보고 여부/묶음 기준/인터페이스별 page·usage·장치 ID·이벤트 서비스 ID·LocationID, "device 로그에 남기기" 버튼), "LED 시험"(Key ID 0~23 Picker + 고정 색 5종 Picker + 적용 버튼 + 결과 줄 + "응답 63바이트를 로그에 남기기"), "LED 전부 끄기"(24키 000000 쓰기 24회). 색 입력은 메뉴에서 텍스트를 받기 어려워 고정 목록(빨강·초록·파랑·흰색·끔)으로 했다. 장치 정보는 device 로그에도 연결·변화 때마다 같은 문장으로 남는다. 이 메뉴 동작은 앱을 눌러 보지 못했고(GUI 조작 불가) 코드와 빌드로만 확인했다.
- **응답 캡처**(P2 인계): 개발용 실행 인자 `-ClaspCaptureP3`이 있으면 연결 직후 제품명 응답·Key ID 20의 LED 응답·Key ID 20의 키 매핑 응답(읽기만) 63바이트를 device 로그에 남기고, Key ID 20에 LED 쓰기 1회(`ff0000`), 1.5초 뒤 원래 색(`123456`)으로 복원(Save 없음)하며 송수신 프레임을 모두 남긴다. 메뉴의 "응답 63바이트를 로그에 남기기"는 쓰기 없이 같은 덤프만 한다. 캡처 바이트는 `docs/clasp-preflight-report.md` 3-1 "추가 확인(Clasp P3 앱 캡처, 2026-11-25)"에 그대로 기록했다. 같은 실행을 두 번 해 바이트가 같음을 확인. LED가 실제로 빨강으로 바뀌었다 돌아온 것은 눈으로 보지 못했고 프레임·에코로만 확인했다.
- **체크섬 확인 결과**: 실제 응답의 체크섬이 F5 규칙(`FrameCodec.checksum`)과 모두 일치했다. 앱이 `parseConfigResponse`(체크섬 불일치를 오류로 처리)로 읽은 LED 24키(Key ID 0~23) 전부, 키 매핑 Key ID 20, 제품명 응답(`isChecksumValid`)에서 실패 0건. `parseConfigResponse`는 고치지 않았다.
- **추가한 테스트**(전체 73개 통과): `CapturedFrameTests`(캡처 4프레임: 체크섬 규칙 일치, LED·키 매핑 응답 파싱 성공, 한 바이트 변조 시 체크섬 오류, 패치 결과가 앱이 실제로 보낸 쓰기 프레임과 바이트 동일, `patchLEDChangesOnlyIndex1_2_and_27_28_29`(인덱스 기준 명시), 복원, 키 매핑 [28] usage 읽기, 섹션 오류, 제품명 응답 확인, 에코, `ResponseMatch` 대응 조건), `DeviceModelsTests`(묶기 3, 기본 필터, 식별 정보, match 대조(시리얼 있음/없음), 미연결, 2대 이상은 먼저 인식된 1대 + 경고, 시리얼로 구분, 선택 장치 A/B ID 변환, 다른 장치 ID 미포함, 기호적 값), `ConfigStoreTests`(ClaspTests: 파일 없음, match 저장·null 시리얼, 모르는 필드 보존, 장치 추가, 깨진 파일은 오류), SuppressionPolicyTests의 store 테스트 교체.
- 빌드(clean build)·테스트 성공, Swift 6 경고·오류 없음(AppIntents 메타데이터 건너뜀 메시지만 있음).
- **앱 실행 확인**(device 로그): 장치 묶음·식별 정보·시리얼 보고·이벤트 서비스 ID·응답 확인("응답 확인됨(제품명 SayoDevice 6x4F)")·LED 24/24 읽기·캡처·종료 시 "HIDChannel 닫음", "HIDTransport 중지", "이벤트 탭 중지"를 확인했다. 확인 후 앱을 종료했다.

### 설계와 달라진 점
- **제품명 응답의 [3]이 0x3c가 아니라 0x34**였다. 설계 F11은 "응답에 UTF-16LE로 들어 있다"만 말하므로 위반은 아니지만, 대응 조건을 `[0]=0x12 + 제품명 포함`으로 두고 [3]은 보지 않는다. 제품명 위치 [7]은 한 건의 관찰이라 코드는 위치를 가정하지 않는다.
- 입력 리포트를 위해 IOHIDManager가 아니라 **선택 인터페이스를 `IOHIDDeviceOpen`으로 연다**(매니저는 모든 HID 장치를 매칭하므로 열면 후보 목록의 다른 장치까지 열게 된다. D11 "다른 장치에는 아무것도 보내지 않는다"를 지키려는 선택). 설계 5.1의 "IOHIDManager 래퍼"는 그대로.
- 설계 7장 "HID 열기 실패 0xe00002c5" 경로는 `IOHIDDeviceOpen` 결과에 적용한다.

### 사용자 확인 필요 항목
- 키패드를 뺐다 꽂은 뒤, 그리고 잠자기에서 깨운 뒤: 메뉴의 "선택 장치의 이벤트 서비스"가 다시 찾음이 되고, 이벤트 서비스 ID가 바뀌어도 입력 차단이 유지되는지, "응답 확인됨"으로 돌아오는지(설계 9장 미확인 항목). 방법: 메뉴 "장치 정보", `/usr/bin/log stream --predicate 'subsystem == "Clasp" AND category == "device"' --level info`. 재시동 후도 같다.
- LED 시험: 메뉴 "LED 시험"에서 Key ID와 색을 골라 적용했을 때 해당 키 LED 색이 실제로 바뀌는지, "LED 전부 끄기"가 24키를 끄는지(쓰기 후 USB를 뺐다 꽂으면 원래 색으로 돌아옴, Save 안 함). 나는 Key ID 20의 쓰기·복원을 프레임·에코로만 확인했고 눈으로는 못 봤으며, 전부 끄기는 실행하지 않았다.
- Karabiner-Elements의 이 키패드 Modify events를 켠 상태에서 앱을 실행했을 때 메뉴에 0xe00002c5 안내가 보이는지(이번 실행은 열기 성공, 재현하지 못함).
- Magic Keyboard가 "후보"에 보이는 것: 기본 필터(키보드 + 0xFF00 이상 인터페이스)를 통과한다. 설계 D11 그대로라 두었다.

### 다음 단계로 넘길 것
- P4: `HIDChannel.onUnsolicited`로 B의 reportID 0x21 입력(종류 `10`의 [8] Key ID)을 받아 InputParser를 만든다. 주기 리포트(`00 28 01 06`, `00 07 NN 0b`)도 여기로 온다.
- P6: 앱 종료 시 24키 LED 끄기(6.4), 장치 연결 시 전체 LED 동기화는 아직 없음. `KeypadInputModel`(P1·P3 임시 모델)은 Coordinator로 대체.
- P7c: 임시 선택 장치 저장(`pickDefaultDeviceIfNeeded`)을 장치 선택 화면으로 대체. 응답 확인 실패 시 "그래도 쓸지" 선택, 드라이버 선택 UI.
- 타임아웃 300ms는 실사용에서 시간 초과가 보이면 조정(채널이 최소·최대 응답 시간을 집계해 로그에 남김).
- `KeypadDevice` 프로토콜에 키 이벤트 스트림과 키 배열은 아직 없다.

### 검증 결과
- 정정: preflight-report 3-1 P3 캡처의 Key ID 20 LED 응답이 61바이트로 잘못 적혀 있어(0 두 개 누락) 로그 원본으로 63바이트로 고침. 같은 절의 4개 프레임이 모두 63바이트이고 CapturedFrameTests 데이터와 바이트 단위로 같음을 스크립트로 확인(코드 변경 없음).
- 2026-11-25 P3-review-1: 수정 필요(주요 1: 문서의 LED 응답 기록이 61바이트). 6da9055에서 고침
- 2026-11-25 P3-review-2: 통과. 캡처 프레임 4개가 문서와 테스트에서 같고 체크섬도 맞음. 테스트 73개 통과
- P2 인계 처리: LED 패치 범위 테스트 추가(실제 응답 기반), 실제 응답 체크섬은 모두 F5와 일치
- 남은 사용자 확인: 장치 정보(시리얼 등), LED 시험과 Key ID 배열, 뽑았다 꽂기, 잠자기·재시동 후 차단과 이벤트 서비스 ID

### 사용자 확인 결과
- 1. 장치 정보(2026-11-25, 사용자가 "device 로그에 남기기"로 확인)
  - 선택 장치: SayoDevice 6x4F / 제조사 SayoDevice / VID 0x8089 PID 0x8
  - **시리얼: 보고함** `0379D03475183D41520000000000` → 설계 9장 미확인 항목 "6x4F 시리얼 번호 보고 여부" 확인. D11 같은 장치 판단은 VID + PID + 시리얼로 한다
  - 묶음 기준: IOUSBHostDevice 0x100002d5a
  - 인터페이스: B page=0xff00 usage=1 장치 0x100002d65 이벤트 0x100002d72 / A page=0x1 usage=6 장치 0x100002d64 이벤트 0x100002d70, 위치 모두 0x20100000
  - 응답 확인됨, 요청 25건, 시간 초과 0건, 응답 1~47ms
  - 다른 후보: Lee의 Magic Keyboard(VID 0x4c PID 0x321, 시리얼 보고함, LocationID 0x7b1a3de3 기준으로 묶임, 인터페이스 4개: 0xff00/75, 0x1/6, 0xff00/11, 0xff00/18). 기본 필터를 통과해 후보로 보인다(review-1 경미, P7c에서 다시 봄)
  - 확인 4의 기준값: 지금 이벤트 서비스 ID A=0x100002d70, B=0x100002d72
- 2. LED 시험(2026-11-25, 사용자 확인): 지정한 Key ID의 키가 지정한 색으로 켜짐, "LED 전부 끄기" 동작함. led 로그: 22:17:31 24키 전부 끔 성공, 22:17:47 Key ID 21 = 0000FF 성공, 22:18:06 Key ID 0 = 00FF00 성공. 켜진 위치가 Key ID 배열과 맞는지는 사용자가 "지정된 Key ID의 LED"로 확인함
- 3. 뽑았다 다시 꽂기(2026-11-25, 사용자 확인 + 메인 세션 로그 정리): 메뉴가 "선택한 장치 미연결" 뒤 다시 연결됨으로 바뀌고, 로그에 "응답 확인됨"이 나옴. 다시 꽂으면 LED는 장치에 저장된 색으로 돌아가고(Save 안 함, D4와 같음), LED를 다시 적용하면 정상 동작
  - 로그(2회 다시 꽂음): 해제 때 suppressor ID가 전부 비워짐 → 연결 때 B, A 순서로 인터페이스가 붙고 이벤트 서비스는 "이벤트 서비스 변경"으로 뒤따라 채워짐 → 응답 확인됨 → LED 24/24 읽음, 시간 초과 0
  - 이벤트 서비스 ID는 다시 꽂을 때마다 바뀜: 처음 A=0x100002d70 / B=0x100002d72 → 22:19:04 A=0x100007753 / B=0x100007755 → 22:19:34 A=0x1000077a3 / B=0x1000077a7. 매번 새 값이 suppressor로 전달됨
- 4. 입력 차단 유지(2026-11-25, 사용자 확인): 다시 꽂은 뒤, 잠자기에서 깨운 뒤, Mac을 다시 시작한 뒤 모두 키패드 입력이 차단됨
  - 재시동(22:26) 후 Clasp 시작(22:29:07) 때 suppressor ID: A.device=0x10000181c A.events=0x1000018cd / B.device=0x100001810 B.events=0x1000018c2. 재시동하면 이벤트 서비스 ID도 바뀌고, 새 값이 전달된다
  - 잠자기 후 ID와 "깨어남" 로그는 남아 있지 않다. info 로그는 재시동하면 사라지고, 진단 로그가 꺼져 있어 drop 기록도 없다. 차단 유지는 사용자 확인으로만 기록한다
- 설계 9장 미확인 항목 "6x4F 시리얼 번호 보고 여부", "다시 연결·잠자기·재시동 후 이벤트 서비스 ID 갱신과 차단 유지"가 확인됨. 설계 문서 반영은 사용자가 한다
- P3 사용자 확인 1~4 완료

## P4 InputParser

### 시작 커밋
e6bd17f

### 한 일
- `ClaspDevice/SayoDevice6x4F/InputParser.swift`: 순수 Swift. `InputIndex`(한 곳, FrameIndex와 같은 기준 = reportID 제외 63바이트 [0]부터): header [0]=0x00, marker [4][5][6]=`00 ff 00`, kind [7], keyID [8], 최소 길이 9. 종류 `10`(누름, [8]=Key ID), `11`([8]=Key ID, 누름 끝 신호). `classify`(상태 없는 분류)와 `process`(D3 방어 상태 포함).
- `ClaspDevice/KeyLayout.swift`: Key ID → 행·열(설계 2장 표, 행 1~6 / 열 1~4). 0~23 밖은 nil.
- `KeypadDevice`에 `onKeyEvent: ((KeyEvent) -> Void)?` 추가(P3 "키 이벤트 스트림 아직 없음" 해소). `SayoDevice6x4F`는 연결 때 파서를 새로 만들고 `HIDChannel.onUnsolicited`에 연결, `disconnect()`에서 콜백 해제와 `reset()`.
- 임시 수신부 `Clasp/Coordinator/KeyEventSink.swift`(P6 Coordinator로 대체 주석): input 로그에 Key ID와 행·열을 남김. `KeypadInputModel.reconcileDriver`에서 연결. 빈 `.gitkeep`은 지움.
- 테스트 `ClaspDeviceTests/InputParserTests.swift`: InputParser 10건, KeyLayout 2건(설계 2장 표 24칸 전부). 빌드·테스트 통과, Swift 6 경고 없음.

#### 판단과 규칙
- **`15` 처리**: 기록상 `15`의 [8]은 Key ID가 아니라 usage(`…15 0e`). 직전 `10`의 [10] usage와 대조하면 일반 키는 맞출 수 있으나(24키 전수에서 `10`의 [10] usage와 키보드 장치 usage가 같음), (a) 서로 다른 키에 같은 usage를 배정할 수 있고 (b) 수정키 키의 usage 위치가 [10]이 아니라 [12](`10 00 12 0a 14 21`)이며 (c) 미디어 키는 `15`가 기록에 없음. 기록으로 확정할 수 없어 `15`는 상태에 쓰지 않는다(무시, debug 로그). 설계 5.1은 `11`·`15` 모두를 방어에 쓴다고 했으나 `11`만 쓴다(아래 "설계와 달라진 점").
- **`11`이 오는가**: 기록에서 일반 키(Key ID 20, 21, 7, 24키 전수 `11` 규칙 [2]=Key ID+1), 수정키 키(키 0: `…11 00`), 미디어 키(키 3: `…11 03`) 모두 `11`이 옴. 수정키 키의 뗌 쪽에는 종류 `13`(`… 13 0a 15 21`)도 오지만 [8]이 Key ID가 아니라 무시한다.
- **연속 10 방어 규칙**: 키별로 "`10`을 받았고 `11`을 아직 못 받음" 집합을 둔다. 집합에 없는 키의 `10`이면 이벤트를 내고 넣는다. 이미 있으면(같은 키의 `10`이 `11` 없이 연속) 버린다. 같은 키의 `11`이 오면 뺀다. 다른 키의 `10`·`11`은 서로 영향 없음. 해제·재연결(disconnect, connect)에서 비운다.
- **알려진 위험**: `11`이 한 번 유실되면 그 키는 다음 해제·재연결까지 눌러도 이벤트가 없다(시간 제한은 기록 근거가 없어 두지 않음). 실제 키 입력에서 `11`이 항상 오는지는 사용자 확인 필요.
- **형식 판별**: [0]=0x00이고 [4][5][6]=`00 ff 00`이며 길이 9 이상이어야 키 리포트로 본다. [4][5][6]은 기록된 모든 키 리포트(`10`/`11`/`13`/`15`/`81`)에 공통이라 넣은 보수적 조건이고, 주기 리포트(`00 28 01 06`, `00 07 NN 0b`)가 우연히 [7]=0x10을 갖는 경우를 줄인다(그 리포트의 [4]~ 이후는 기록이 없다). [1][2](체크섬으로 보이나 계산식 미확인)와 [3](길이로 보이나 미확인)은 판단에 쓰지 않는다.
- **무시하는 리포트**: [0]≠0x00(설정 응답·에코·Save 응답은 [0]=0x12, 그리고 HIDChannel pending이 먼저 가져감), 길이 9 미만(기록된 주기 리포트 `00 28 01 06`, `00 07 NN 0b`는 4바이트까지만 기록), [4][5][6]이 `00 ff 00` 아님, 종류 `11`/`15`/`13`/`81` 및 모르는 종류(상태 갱신은 `11`만), Key ID 0~23 밖(warning 로그).
- **onUnsolicited 확인**: `HIDChannel.received`는 pending 조건에 맞으면 요청에 돌려주고 아니면 `onUnsolicited`로 보낸다. 따라서 응답은 먼저 처리되고 대응되지 않은 프레임만 파서로 온다.

### 테스트 데이터 판단
- 기록된 바이트 그대로: `00 4c 23 08 00 ff 00 10 14 14 0e`, `00 37 15 06 00 ff 00 11 14`, `00 3b 0f 06 00 ff 00 15 0e`, `00 50 2c 08 00 ff 00 13 0a 15 21`, `00 a8 70 07 00 ff 00 81 6f 00`, `00 a8 01 07 00 ff 00 81 00`, `00 28 01 06`, 설정 응답 앞부분, Save 응답 `12 32 12 04 00 0d 00 00`.
- 24키 전수 테스트(`10`의 Key ID 위치): 기록의 규칙(`[1]=0x4c, [2]=(Key ID+usage+1)&0xFF`, `11`의 `[1]=0x37, [2]=Key ID+1`)으로 프레임을 만들고, 생성 규칙이 Key ID 20의 기록된 프레임과 같은지도 테스트했다. 규칙은 24키에서 확인된 것이다. 파서는 [1][2]를 읽지 않는다.
- 일부만 기록된 리포트는 63바이트로 채우지 않고 기록된 길이로 넣었다(파서가 [8]까지만 보므로 가능). 63바이트로 채운 테스트는 두 건뿐이며(길이 독립, 주기 리포트 4바이트 + 0 채움) 채운 0은 기록값이 아니고 "파서가 읽지 않는 위치"를 확인하는 용도다. 채운 0이 기록값처럼 보이지 않게 테스트 주석에 적었다.
- 기록이 없어 지어낸 것에 가까운 부분: 수정키 키 0의 `10` 프레임(`…10 00 12 0a 14 21`)은 [1][2]가 기록에 없어 0으로 두었고([3]=0x0a만 기록), 미디어 키 3의 `10`(`…10 03 00`)도 [1][2][3]을 규칙·0으로 채웠다. 파서가 읽지 않는 위치임을 주석에 적었다. Key ID 범위 밖 테스트는 기록 데이터의 [8]만 24, 255로 바꾼 변형이다(주석에 적음). 실제 캡처 없음: 이 항목들은 "기록 일부 + 파서가 읽는 위치만 기록 그대로"이며, 완전한 실제 프레임은 사용자가 키를 눌러야 캡처할 수 있다.

### 설계와 달라진 점
- 설계 5.1/D3는 `11`·`15`를 연속 `10` 방어에 쓴다고 했으나 `15`는 쓰지 않는다. `15`의 [8]이 usage라 어느 키의 뗌인지 기록으로 확정되지 않기 때문(위 판단). `11`만으로 방어한다.
- 설계 5.1에 없는 [4][5][6]=`00 ff 00` 형식 조건을 키 리포트 판별에 추가했다(기록된 모든 키 리포트 공통).
- 사용자 결정(2026-11-25): A. `11`만 뗌 신호로 쓰고 `15`는 쓰지 않는다(구현 유지). B. [4][5][6]=`00 ff 00` 판별 조건 유지. 설계 D3·5.1 문구 수정은 Chat에서 한다. 코드 동작은 바꾸지 않았다.

### 테스트 데이터 없음 (검증 1 수정)
- 기록되지 않은 바이트를 채운 테스트를 지웠다: 24키 전수 생성 프레임, 수정키 키 0의 `10`, 미디어 키 3의 `10`, 63바이트 0 채움 2건, 키 21 독립 테스트(기록 프레임이 `…`로 생략됨).
- "테스트 데이터 없음(사용자 확인 1의 캡처로 채움)": 24키 각각의 `10`/`11` 실제 프레임, 수정키·미디어 키의 `10`, 키 간 독립. 키 누름은 info 로그 `키 리포트 10 …`에 원본 63바이트, `11`과 연속 10 무시도 원본이 info로 남는다(그 밖의 무시는 debug).
- 24키 부분(24키 `10`/`11` 프레임, 키 간 독립)은 P4 후속에서 실제 캡처로 해결됨. 수정키·미디어 키 `10`은 여전히 데이터 없음
- 남은 테스트는 기록 바이트 그대로이거나, 기록 프레임의 [8]만 바꾼 범위 밖 Key ID 변형뿐이다.

### 사용자 확인 필요 항목
- 앱을 실행한 채 키를 눌러 input 로그(`Clasp:input`)에 "키 누름 Key ID N (행 R 열 C)"이 한 번씩만 남는지(일반 키, 수정키 조합 키, 미디어 키 포함), 빠르게 연타·길게 눌렀을 때 누락이나 중복이 없는지. 확인 명령 예: `/usr/bin/log show --last 2m --predicate 'subsystem == "Clasp" AND category == "input"' --info --debug`
- `11`이 모든 누름에서 오는지(오지 않으면 그 키는 다음 해제·재연결까지 이벤트가 막힘).
- 주기 리포트(`00 28 01 06`, `00 07 NN 0b`)가 실제로 오는 시점. 이번 실행에서는 키를 누르지 않고 약 35초 대기했을 때 한 건도 로그에 없었다(debug 로그 포함).

### 다음 단계로 넘길 것
- P6: `KeyEventSink`를 Coordinator로 대체(Key ID → 바인딩 → 동작). `KeypadDevice.onKeyEvent`는 단일 콜백이라 Coordinator가 하나만 설정한다.
- 연속 10 방어의 `11` 유실 위험(위). 실사용에서 막히는 키가 보이면 시간 제한 등을 사용자와 정한다.
- 주기 리포트의 의미·주기, `15`의 키 대응은 여전히 미확인.

### 검증 결과
- 2026-11-25 P4-review-1: 수정 필요(주요: 기록되지 않은 바이트를 채운 테스트). 사용자 결정 A(뗌 신호로 11만 씀), B([4][5][6]=00 ff 00 판별)는 구현대로 유지
- 2026-11-25 P4-review-2: 통과(d59f9df). 테스트 프레임이 모두 문서 기록과 같음. 키 리포트 원본을 input 로그(info)에 남김
- 사용자 확인 1의 로그로 24키 실제 키 리포트를 얻으면 사전 확인 문서에 기록하고 테스트를 보강한다(다음 단계 또는 별도 작업)

### 사용자 확인 결과
- 2026-11-26 사용자 확인 1·2: 사용자 보고 "정상". 사용자가 붙여 준 input 로그(10:07:08~10:07:19)를 메인 세션이 정리했다
  - 24키를 행 1부터 누른 Key ID 순서가 0,1,2,3 / 7,6,5,4 / 8,9,10,11 / 15,14,13,12 / 16,17,18,19 / 23,22,21,20으로 설계 2장 배열과 같고, 로그의 행·열도 표와 같다
  - 키마다 `키 누름`이 한 번, `11`이 한 번 왔다. `연속 10 무시`는 없었다. 길게 누른 키(Key ID 8 약 1.2초, Key ID 16 약 2초)도 이벤트는 한 번이었다
  - 연타는 사용자 보고로만 확인했다(붙여 준 로그에는 없다)
  - 키 설정은 A~X(usage 0x04~0x1b)였다. 48프레임 모두 `10`은 [1]=0x4c, [2]=(Key ID+usage+1)&0xFF, [7]=0x10, [8]=Key ID, [10]=usage이고, `11`은 [1]=0x37, [2]=Key ID+1, [7]=0x11, [8]=Key ID다(사전 확인 3-1 규칙과 같음). [4][5][6]은 모두 `00 ff 00`
- 실제 키 리포트 48프레임: docs/reference/captures/p4-keys.md 로 옮김(2026-11-26)
- 남은 일: 이 캡처를 사전 확인 문서에 기록하고 InputParserTests를 보강하는 것(지운 24키 테스트를 실제 데이터로 되살림)은 implementer에게 맡길 수 있다. 수정키·미디어 키의 `10`은 이번 캡처에 없다(키 설정이 A~X라서)

## P4 후속: 24키 테스트 복원

### 시작 커밋
930aa46

### 한 일
- ClaspDeviceTests/InputParserTests.swift만 수정(제품 코드 변경 없음). docs/reference/captures/p4-keys.md의 48프레임(63바이트)을 `Capture.frames`에 표 그대로 복사하고 출처·캡처 일시 주석을 달았다
- 24키 테스트 복원(`InputParserCaptureTests`, 인덱스는 reportID 제외 [0] 기준, [7]=종류, [8]=Key ID): 48프레임 구성·63바이트, 전 프레임 [4][5][6]=`00 ff 00`, 24개 `10` → `.press(keyID:)`, 24개 `11` → `.pressEnd(keyID:)`, 캡처 순서 처리 시 keyDown 24번(Key ID 순서 0,1,2,3,7,6,5,4,…,23,22,21,20)·duplicatePress 0번, 서로 다른 키(Key 0·1) 독립, 같은 키 `10` 두 번 → duplicatePress 후 `11` 뒤 다시 keyDown, KeyLayout 행 i/4+1·열 i%4+1
- 기존 사전 확인 문서 기반 테스트는 그대로. 수정키·미디어 키 `10`은 여전히 테스트 데이터 없음
- 데이터 일치 확인: 표 48행과 테스트 소스의 (종류, Key ID, 63바이트)를 스크립트로 대조해 모두 같음(48/48)
- 빌드·테스트(xcodebuild build/test): 성공

### 설계와 달라진 점
- 없음

### 사용자 확인 필요
- 없음

### 다음 단계로 넘길 것
- 수정키·미디어 키 `10` 캡처 확보 시 테스트 추가

### 검증 결과
- 2026-11-26 P4-followup-review-1: 통과. 테스트 프레임 48개가 p4-keys.md와 순서·바이트 모두 같음. 새 테스트 8개를 포함한 전체 테스트 성공. 캡처 표 머리에 16진/10진 표시를 붙임

## P5 AppMonitor, LEDPolicy

### 시작 커밋
834bae9

### 한 일
- Clasp/Domain/AppMonitor.swift: 시작 시 runningApplications로 pid→bundleId 표와 runningBundleIds 초기화, didLaunch/didTerminate로 유지, didActivate는 frontmostBundleId에 값만 보관. 같은 bundleId 다중 인스턴스는 pid별로 추적해 하나가 종료돼도 남아 있으면 실행 중 유지. 실행 여부가 바뀐 bundleId만 onRunningChanged로 알림. 스레드: NSWorkspace 알림은 메인 스레드에서 오고, `queue: .main` + MainActor.assumeIsolated로 처리(기존 종료 알림과 같은 방식, 락 없음). stop()/deinit에서 관찰 해제.
- Clasp/Domain/LEDPolicy.swift(순수): target(6.3), changedKeys(ledState에 없는 키는 바뀜, among으로 키 제한), keys(boundTo:). ClaspTests/LEDPolicyTests.swift 11개(동작 미지정 → 끔, 바뀐 키만, 무효화 후 24키 전부, 앱 키만 등).
- Clasp/Domain/TemporaryBindings.swift: Lightroom(com.adobe.LightroomClassicCC7) Key 0~3 동작 있음, Key 4~7 동작 없음(꺼짐), Logic(com.apple.logic10) Key 8~11. 색: Lightroom 앰버 FF9A00, Logic 시안 00E5FF(D10 "잘 보이는 색", 계열이 멀어 구분됨). P6a에서 설정 파일로 대체 주석.
- Clasp/Coordinator/LEDSynchronizer.swift(임시, P6 Coordinator로 대체): 요청을 대기 범위(전체/앱 집합)에 합치고 쓰기 루프 하나만 돈다. pass마다 그 시점의 runningBundleIds로 목표 계산 → driver.ledState와 비교 → 바뀐 키만 setLED(직렬 큐). 쓰는 중 들어온 요청은 다음 pass로 처리되어 오래된 목표가 나중 것을 덮지 않음. 실패한 키는 ledState가 비워져 다음 동기화에서 재시도. 로그(led): 요청 이유, 바뀐 키 수와 키별 색, 결과, 실패.
- KeypadInputModel: 연결(재연결 포함) connect 완료 뒤 전체 동기화, 장치 해제 시 detach(쓰지 않음, 무효화는 disconnect), 메뉴 진단에 대상 앱 실행 여부와 마지막 동기화 결과 한 줄.
- 종료: ClaspApp에 @NSApplicationDelegateAdaptor(ClaspAppDelegate). applicationShouldTerminate에서 장치가 ready면 .terminateLater, 쓰기 루프를 멈추고 기다린 뒤 켜져 있는(상태 모르는 포함) 키만 끄고(Save 없음) shutdown → reply(true). 제한 시간 3초(쓰기 1건 17~58ms, 재시도 시 최대 약 0.6초, 24건은 보통 1.5초 안쪽; 장치 무응답이어도 앱이 멈추지 않게). 장치 미연결/미준비면 바로 종료. shutdown은 중복 호출 안전(willTerminate와 겹침).

### 설계와 달라진 점
- 사용자 결정(2026-11-26)으로 설계 문구대로 바꿈: 연결마다 ledState를 비운 채(읽은 프레임은 쓰기 바탕으로만 보관) 24키를 모두 쓰고, 종료 때도 24키 모두에 000000을 쓴다.

### 사용자 확인 필요 항목
- 장치 LED가 실제로 앰버/시안으로 켜지고 앱 종료·Clasp 종료 때 꺼지는지 육안 확인(로그로는 쓰기 성공만 확인).
- 색 앰버 FF9A00·시안 00E5FF는 초안이며 라벨 부착 후 확정.
- 장치 분리·재연결 시 전체 동기화는 이번에 실행해 보지 않음(코드 경로만).

### 다음 단계로 넘길 것
- LEDSynchronizer, TemporaryBindings, KeypadInputModel.current/beginTermination은 P6 Coordinator·P6a 설정 파일로 대체. 일시 정지(Q3)·미리보기(제안 ③)·바인딩 변경 시 갱신은 미구현.
- frontmostBundleId는 값만 보관.

### 검증 결과
- 구현 직후 빌드·테스트 성공(경고 없음). 실행 확인(2026-11-26): 시작 시 "전체 24키 바뀜 성공(수정 후 재확인은 아래)", Logic 실행 → Key 8~11 00E5FF 쓰기, 종료 → 000000, Lightroom 실행 → Key 0~3 FF9A00(4~7 변화 없음), Clasp 종료(osascript quit) 시 "종료: 24키 끔, 쓸 키 4개(수정 전) → 실패 0개 → 탭 중지 → 채널 닫음 → 트랜스포트 중지" 로그가 끝까지 남음. 확인 후 Lightroom·Logic·Clasp 종료함.

- 수정 1회(P5-review-1): 연결 시 ledState 미채움·24키 전체 쓰기, 종료 시 24키 모두 끄기로 변경. captureSequence 복원은 storedLEDColor(ledFrames 기준).
- 수정 후 실행 확인: 연결 시 "바뀐 키 24개 … 성공", 종료 시 "쓸 키 24개 … 실패 0개", Clasp 정상 종료.
- 2026-11-26 P5-review-1: 수정 필요. 사용자 결정으로 설계 문구대로 바꿈(연결 시 ledState를 비우고 24키 전체 쓰기, 종료 시 24키 모두 끄기)
- 2026-11-26 P5-review-2: 통과(df69fb0). 메인 세션 실행 확인: 시작 때 "바뀐 키 24개 성공", 종료 때 "쓸 키 24개, 실패 0개" 후 정상 종료. 빌드·테스트 성공

### 사용자 확인 결과
- 2026-11-26 사용자 확인 1~3 모두 정상(사용자 보고)
  - 1. Lightroom Classic 실행·종료에 따라 Key 0~3 앰버(FF9A00) 켜짐·꺼짐, Key 4~7은 계속 꺼짐(동작 미지정, Q1). Logic Pro 실행·종료에 따라 Key 8~11 시안(00E5FF) 켜짐·꺼짐
  - 2. Clasp 종료 시 24키 LED 모두 꺼짐(D6)
  - 3. 대상 앱 실행 중 키패드를 다시 꽂으면 LED가 다시 맞춰짐(6.4 장치 연결 시 전체 동기화)
- P5 사용자 확인 완료

## P6a BindingStore, ActionExecutor, Coordinator, 일시 정지

### 시작 커밋
e2ae66d

### 사용자 결정 (시작 전, 2026-11-26)
- 동작 JSON 형식(설계 6.1 예시에 menu만 있어 정함)
  - keystroke: `{"type":"keystroke","key":"b","modifiers":["cmd"]}`
  - keySequence: `{"type":"keySequence","steps":[{"key":"a","modifiers":["cmd"]},{"key":"e","modifiers":["option","cmd"],"delayMs":200}]}` — delayMs는 그 단계 앞의 대기, 없으면 기본값(구현이 정하고 기록)
  - menu: 설계 6.1 그대로 `{"type":"menu","path":[...]}`
  - 수정키 이름 cmd / option / shift / control(P1b와 같음)

### 한 일
- Clasp/Domain/BindingStore.swift (P3 ConfigStore·P5 TemporaryBindings 대체, 둘과 ConfigStoreTests 삭제)
  - 6.1 스키마 전체 모델: ClaspConfig(schemaVersion, activeDeviceId, led.offColor, ui.pressHud, pause.keepOnRelaunch/paused, devices[]) / DeviceConfig(id, driver, match, keys[], bindings[]) / KeyName(keyId, name) / KeyBinding(keyId, app{bundleId,name}, action?, ledColor). 이름 `Binding`은 SwiftUI와 겹쳐 `KeyBinding`.
  - 기본값: pressHud true, keepOnRelaunch true, paused false, offColor "000000". 섹션이 없는 파일(P3 형식)은 이 기본값으로 읽힌다.
  - 읽기 방식: JSON을 트리(JSONValue)로 읽어 모델로 옮긴다(Codable 합성을 쓰면 항목 하나의 오류가 파일 전체 실패가 되므로). 모르는 동작 type, 빠진 ledColor, 알 수 없는 키·수정키 이름, keyId 중복, 장치 id 중복 등 항목 단위 오류는 그 항목만 `rejected*`에 원본 그대로 보관(저장 때 되살려 사용자 내용을 지우지 않음)하고 LED·동작에서 제외, issues(로그 + 메뉴 "경고:")로 알린다. 모르는 필드(root·장치·키·바인딩 수준)는 extra로 보존.
  - 원자적 저장: 같은 폴더의 임시 파일(`.config.json.tmp-<UUID>`)에 다 쓴 뒤 replaceItemAt로 교체. 실패하면 임시 파일을 지우고 원본 유지.
  - 손상 파일(JSON 파싱 실패·최상위가 객체 아님): `config.json.broken-<yyyyMMdd-HHmmss>`로 이동(백업) 후 기본값으로 시작, issues로 알림. 지원하지 않는 schemaVersion(없음·정수 아님·1이 아님)도 같은 방식(`.unsupported-<날짜>`): 더 새 버전이 쓴 파일일 수 있어 덮어쓰면 내용을 잃고, 이 버전이 해석할 수도 없기 때문. 읽기 자체가 실패하거나 백업을 못 하면 기본값으로 동작하되 저장을 막는다(canSave=false, 원본 보호).
  - 저장 시점(Q4): 장치 임시 선택(pickDefaultDeviceIfNeeded)과 일시 정지 상태 변경뿐.
  - 단위 테스트 BindingStoreTests: 6.1 예시 왕복, 기본값, P3 형식 읽기, 동작 3종+null+생략, 잘못된 바인딩 제외·보존, 알 수 없는 키·수정키, 손상 백업, schemaVersion 2 백업, 임시 파일 경로·잔여물 없음, 쓰기 실패 시 원본 유지.
- Clasp/Domain/ActionSpec.swift: 동작 모델(keystroke / keySequence(steps: KeyStep{combo, delayMs?}) / menu(path)), JSON 읽기·쓰기(사용자 결정 형식), 요약 문자열.
  - 기본 지연: delayMs 없으면 첫 단계 0ms, 이후 단계 200ms (`ActionSpec.defaultStepDelayMs`). 근거: 측정값이 없어 사용자 결정 예시(200)에 맞춘 개발 중 값 [미확인: 실제 앱에서 모자라면 delayMs로 늘린다]. delayMs 범위 0~10000 밖은 오류.
  - 수정키 이름은 cmd/option/shift/control(P1b KeyModifier, 별칭 command/opt/alt/ctrl도 읽음, 저장은 정식 이름·원래 순서 유지). 키 이름은 KeyCodeTable(영문자·숫자)에 있어야 한다. 없으면 로드 시 그 바인딩 제외.
- Clasp/Domain/ActionExecutor.swift (P1bActionExecutor 대체, P1bAction·P1bTestConfig·P1bTestModel·P1bTestMenu 삭제), AXMenuNavigator.swift 분리. keystroke / keySequence / menu. 결과: 성공 / 건너뜀(보내려는 순간 앞에 없음) / 실패(이유). 대상 PID와 `stillFrontmost` 확인 클로저를 인자로 받는다. 활성화 코드 없음. 손쉬운 사용 권한이 없으면 아무것도 보내지 않고 실패(7장).
  - keySequence 중 대상 앱이 최전면에서 벗어나면: 각 단계 앞(지연 뒤)에서 확인하고, 벗어났으면 그 단계부터 남은 단계를 보내지 않고 중단해 `.leftForeground` 실패로 돌려준다(이미 보낸 단계는 되돌릴 수 없고, 다른 앱에 나머지 키가 가는 것이 더 위험). 첫 단계 앞에서 벗어났으면 아무것도 보내지 않은 것이므로 실패가 아니라 "앱이 앞에 없음". keystroke·menu도 보내기 직전에 같은 확인을 한다(Coordinator 판정과 실행 사이 대기열 시간 때문).
- Clasp/Domain/PressDecision.swift (순수): FrontmostApp, PressDecision.decide(binding, runningBundleIds, frontmost), PressOutcome 6종, KeyPressResult(keyID, keyName, appName, actionSummary, ledColor, outcome). ledColor는 요청 목록(키 ID·키 이름·앱 이름·동작 요약·결과)에 더한 값(D13 테두리 색용). PressDecisionTests로 6종과 값 조립, 단계 지연 기본값 검증.
- Clasp/Coordinator/Coordinator.swift (KeyEventSink 삭제, AppMonitor·LEDSynchronizer 소유, 설정·일시 정지 소유). 판정 순서: 일시 정지(로그만) → 설정 창 열림(settingsWindowOpen, 지금 항상 false, P7a 연결 자리) → 키 누른 시점의 NSWorkspace.frontmostApplication(bundleId, PID) → PressDecision(바인딩 없음 → 동작 미지정 → 앱 실행 안 됨 → 앱이 앞에 없음 → 실행). 실행은 앞에 있는 인스턴스의 PID로. 실행은 누른 순서대로 하나씩(Task 체인, keySequence 지연 중 다른 키가 섞이지 않게; 대기 중 일시 정지되면 보내지 않음). 결과는 `onPressResult` 콜백으로 내보내고 action 로그에 남긴다.
- Clasp/Coordinator/FailureNotifier.swift: 실행 실패 알림(UserNotifications). 해석: 실패 1건마다 알림 1개(재시도·반복 없음), 같은 키가 연속 실패하면 알림 식별자(`clasp.failure.key<ID>`)가 같아 알림 센터에서 앞의 것을 교체(쌓이지 않음). 권한: 첫 실패 때 요청(시작 때 묻지 않음, `.alert`), 거부·요청 실패면 알림 없이 action 로그에 경고. "앱이 앞에 없음" 등 실패 아닌 결과는 알리지 않는다(7장). P6b 전까지 ui.pressHud와 관계없이 항상 이 경로(코드 주석에 근거, P6b에서 `!pressHud` 조건으로).
- 일시 정지(Q3, 8.1): 메뉴바 "일시 정지 / 다시 시작"(아이콘도 pause.circle로). 일시 정지 중: EventSuppressor 그대로(입력 차단 유지), LED 24키 모두 끔(ledState와 관계없이 강제 24키 쓰기, Save 없음 — P6a-review-1 주요 1), 동작 없음(결과는 로그만, onPressResult 호출 없음). 다시 시작: LEDSynchronizer가 ledState와 관계없이 24키를 강제로 전부 다시 씀(드라이버 변경 없이 pendingForce로 구현). 정지 중 장치 재연결(attach)·앱 실행·종료 알림은 목표가 "24키 끔"이라 LED를 켜지 않는다(앱 알림은 요청 자체를 무시). pause.paused 저장, 재실행 시 keepOnRelaunch가 true면 이어서 정지로 시작(시작 시 LED 끔), false면 동작 상태. 종료 시 24키 끔은 그대로.
- LEDSynchronizer: 바인딩을 외부에서 받음(updateBindings), paused 지원. 쓰는 도중 정지·해제되면 그 pass를 멈추고 다음 pass가 처리.
- KeypadInputModel: 설정·LED·키 처리를 Coordinator에 위임(ConfigFile/ConfigStore/ledSync/appMonitor/keyEventSink 제거). 메뉴 "경고:" 줄은 coordinator.configIssues.
- P1b 시험 메뉴: **개발 빌드(#if DEBUG)에서만 보이는 "개발 (DEBUG)" 메뉴로 줄이고 "메뉴 구조 덤프"만 남겼다**(Clasp/UI/DevMenu.swift). 시험 항목 실행·p1b-test.json 코드는 제거(정식 경로는 config.json + Coordinator). 덤프를 남긴 근거: 사용자 확인 1에서 menu 동작에 적을 실제 메뉴 이름(한국어)을 확인하는 데 쓸모가 있다. 제안 ①(P7b)이 생기면 제거. CLAUDE.md 명령(`xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' build`)의 기본 구성은 Debug(`-showBuildSettings`: CONFIGURATION=Debug, Build/Products/Debug)라 그렇게 빌드한 앱에도 이 메뉴가 보인다(2026-11-26 확인). 사용자가 이미 아는 이름(`파일 › 사전 설정으로 내보내기 › for_Instagram`, P1b 게이트 기록)만 쓸 거면 필요 없다. ~/Library/Application Support/Clasp/p1b-test.json은 남아 있지만 더 이상 읽지 않는다.
- EventSuppressor 읽기 결과(코드 변경 없음, ClaspDevice/EventSuppressor.swift TapContext.handle):
  - tapDisabledByTimeout/ByUserInput: 콜백에서 context에 보관한 같은 CFMachPort로 CGEvent.tapEnable(enable: true)를 부르고(Mutex로 읽음), 경고 로그를 남긴다. 맞다.
  - 포트는 start()에서 tapEnable 직후 setPort로 넣고 stop()에서 nil로 비운다. 콜백은 메인 런루프에서만 불리므로(start/stop도 메인) 설치 도중 끼어들 수 없다. 포트가 nil이면(= stop 이후, 이때는 소스가 제거·포트가 invalidate되어 콜백이 오지 않음) tapEnable을 건너뛰지만 로그 문구는 "다시 켬"으로 남는다: 실제로는 닿지 않는 경로이고 경미(문구만 부정확).
  - 비활성 이벤트는 `Unmanaged.passUnretained(event)`로 돌려준다(통과). 비활성 알림 이벤트의 반환값은 무시되므로 문제 없다. 그 외 모르는 type도 통과.
  - 재활성화 뒤 비활성 시간 동안 놓친 키 이벤트는 차단되지 않는다(타임아웃 방지 대책은 콜백이 가벼운 것뿐: Mutex 조회와 dlsym 포인터 호출, 로그). 문제로 보이는 것은 없음.

### 설계와 달라진 점
- 이름: `Binding` → `KeyBinding`(SwiftUI 충돌). 설계 6.1 필드 이름은 JSON에서 그대로.
- `led.offColor`는 모델·저장에만 있고 LED 쓰기에는 아직 쓰지 않는다(소등은 D5대로 000000 고정). 설정 화면(P7)에서 값을 바꿀 수 있게 되면 연결.
- 일시 정지 해제 시 "ledState 무효화"는 드라이버를 건드리지 않고 동기화 쪽의 24키 강제 쓰기로 구현(결과 동일, ClaspDevice 변경 없음).
- 7장 "동작 실행 실패 ... 키 누름 표시, 꺼 두었으면 알림 1회": P6b 전이라 표시가 없어 항상 알림 경로 사용(지시대로).
- 결과 종류에 쓰이지 않는 실행 직전 재확인(건너뜀) 추가: 판정 시점과 실제 전송 사이에 앞 앱이 바뀌면 보내지 않는다(D2).

### 사용자 확인 필요 항목
1. config.json에 바인딩을 직접 적어 동작 확인. 앱을 끈 뒤 `~/Library/Application Support/Clasp/config.json`의 `devices[0]`에 `keys`와 `bindings`를 넣는다(현재 파일은 시작 전과 같은 원본이고 바인딩이 없어 LED가 모두 꺼진다). 예(Key 0~3은 사전조사·P1b 기록의 동작. Key ID, 색은 임의):
```json
"keys": [
  { "keyId": 0, "name": "Logic 바운스" },
  { "keyId": 1, "name": "Lightroom Instagram" }
],
"bindings": [
  {
    "keyId": 0,
    "app": { "bundleId": "com.apple.logic10", "name": "Logic Pro" },
    "action": { "type": "keystroke", "key": "b", "modifiers": ["cmd"] },
    "ledColor": "00E5FF"
  },
  {
    "keyId": 1,
    "app": { "bundleId": "com.adobe.LightroomClassicCC7", "name": "Lightroom Classic" },
    "action": { "type": "menu", "path": ["파일", "사전 설정으로 내보내기", "for_Instagram"] },
    "ledColor": "FF9A00"
  },
  {
    "keyId": 2,
    "app": { "bundleId": "com.apple.logic10", "name": "Logic Pro" },
    "action": { "type": "keySequence", "steps": [
      { "key": "a", "modifiers": ["cmd"] },
      { "key": "e", "modifiers": ["option", "cmd"], "delayMs": 200 }
    ] },
    "ledColor": "00E5FF"
  },
  {
    "keyId": 3,
    "app": { "bundleId": "com.adobe.LightroomClassicCC7", "name": "Lightroom Classic" },
    "action": null,
    "ledColor": "FF9A00"
  }
]
```
   (Logic ⌘B는 P1b 사전조사 동작, ⌥⌘E는 사전조사의 단계 예. ⌘A는 Logic 안 포커스 위치에 따라 달라질 수 있어 개발 중 실제로 확인 필요(D2). Lightroom 메뉴 이름은 P1b 게이트 기록(한국어)대로. 키 3은 동작 미지정이라 LED가 꺼져 있어야 한다.)
2. 확인할 것: 대상 앱을 앞에 두고 키 → 동작 실행(⌘B 바운스 창 등은 확인 후 취소). 앱이 뒤에 있을 때 키 → 아무 일 없음(로그 "앱이 앞에 없음"). 앱이 꺼져 있을 때 → LED 꺼짐·반응 없음. 메뉴 경로를 일부러 틀리게 적었을 때 → 알림 센터에 "Clasp: … 동작 실패"(첫 실패 때 알림 권한 요청이 뜸). 메뉴바 "일시 정지" → LED 모두 꺼지고 키 눌러도 동작 없음·원래 문자 입력 차단 유지, "다시 시작" → LED 복구. 일시 정지한 채 Clasp 종료·재실행 → 정지 상태로 시작(LED 꺼짐).
3. 이 단계에서 실제 키패드 키를 눌러 동작을 실행해 보지는 않았다(아래 검증 참고). 첫 실행 결과가 설계와 다르면 알려 달라.

### 다음 단계로 넘길 것
- onPressResult(KeyPressResult)에 P6b 키 누름 표시를 연결하고 알림 경로를 `!config.ui.pressHud` 조건으로 좁힌다. 키 누름 표시가 쓸 6×4 위치는 KeyLayout.position(ofKeyID:).
- settingsWindowOpen은 P7a, 바인딩 변경 시 LED 갱신은 ledSync.updateBindings(저장 시, Q4).
- 동작 실행의 최전면 판단은 키 누른 시점 NSWorkspace.frontmostApplication이며 AppMonitor.frontmostBundleId는 여전히 값만 보관.
- DevMenu(DEBUG)는 P7b에서 제거.

### 검증 결과
- 수정 1회(P6a-review-1): 일시 정지도 강제 24키 끄기, 위 Release 기록 정정, ActionResult→PressOutcome 순수 함수 `PressDecision.outcome(for:)`와 테스트 추가.
- (구현 직후) 빌드·테스트(CLAUDE.md 명령) 성공, Swift 6 경고 없음. 단위 테스트 118개 통과(신규 BindingStoreTests, PressDecisionTests).
- 실행 확인(2026-11-26, Debug 빌드, 시작 전 config.json 백업 후): 기존 config.json(P3 형식)을 읽어 "장치 1개, 바인딩 0개", 바인딩이 없으니 연결 때 24키 모두 000000. 메뉴바에서 "일시 정지"(osascript로 클릭) → "일시 정지" 로그, "동기화 전체(일시 정지: 끔)", config.json의 pause.paused=true 저장. Clasp 종료 후 재실행 → "일시 정지 이어서 시작", 시작 LED 24키 끔. 시험용 임시 바인딩(Finder, Key 0 시안)을 넣은 상태에서 "다시 시작" → "동기화 전체(강제 24키): 0=00E5FF", "일시 정지" → "바뀐 키 1개 0=000000"(수정 전 동작, 수정 후는 아래 재확인). 잘못된 동작 type(applescript) 바인딩은 "알 수 없는 동작 종류"로 제외되고 나머지는 정상 로드. 종료 시 24키 끄기 실패 0개로 정상 종료. 실제 키 누름·동작 실행·알림 표시는 확인하지 못함(사람이 키를 눌러야 함).
- 확인 뒤 config.json을 시작 전 백업 그대로 복원(pause.paused 키 없음 = false, 바인딩 없음). Clasp는 종료함.
- 수정 후 재확인(2026-11-26): 빌드·테스트 성공(경고 없음). 실행해 "일시 정지" → "동기화 전체(일시 정지: 끔)(강제 24키): 바뀐 키 24개 … 성공". 다시 시작 후 종료, config.json은 시작 전 백업으로 복원(pause.paused 없음=false), Clasp 종료함.
- 2026-11-26 P6a-review-1: 수정 필요(주요: 일시 정지 때 바뀐 키만 끔 → 6.4대로 24키). 경미: Release 기록 정정, 결과 변환 테스트
- 2026-11-26 P6a-review-2: 통과(afec33d). 결과 6종 모두 단위 테스트 있음. D2 활성화 코드 없음(설정 창 NSApp.activate만). 저장 원자성·손상 처리·Q3·재실행 이어감 확인. EventSuppressor 탭 재활성화는 코드상 맞음

### 사용자 확인 결과
- 2026-11-26 사용자 확인 1~4 모두 정상(사용자 보고). config.json에 Key 0~3 바인딩(Logic ⌘B, Lightroom 파일 › 사전 설정으로 내보내기 › for_Instagram, Logic ⌘A → ⌥⌘E, 동작 미지정)을 넣고 확인
- 메인 세션이 action·ui 로그(최근 3시간)를 정리한 결과: 결과 "실행됨" 2, "앱이 앞에 없음" 2, "앱 실행 안 됨" 1, "바인딩 없음" 3. 일시 정지 1회, 다시 시작 1회, 일시 정지 중 무시된 키 8건
- 일시 정지 상태로 재실행해 이어지는지는 사용자 보고로 기록한다. 해당 시작 로그("일시 정지 이어서 시작")는 이번 조회 범위에 없었다
- P6a 사용자 확인 완료

## P6b PressHUD

### 시작 커밋
fbb6149

### 한 일
- Clasp/UI/PressHUD.swift: `PressHUDPanel`(NSPanel) + `PressHUD`(표시·교체·페이드).
  - 패널: styleMask [.borderless, .nonactivatingPanel], canBecomeKey/canBecomeMain false, ignoresMouseEvents true(클릭 통과), hidesOnDeactivate false, becomesKeyOnlyIfNeeded, isFloatingPanel, 투명 배경·그림자, animationBehavior .none.
  - level `.statusBar`(실행 시 CGWindowList layer 25 확인). 근거: 일반 창·Dock 위, fullScreenAuxiliary와 함께 전체 화면 앱 Space 위. `.screenSaver`는 메뉴·시스템 UI까지 가려 쓰지 않음.
  - collectionBehavior [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle].
  - 띄우기는 `orderFrontRegardless()`만. makeKey·NSApp.activate 호출 없음. 표시 중 새 누름은 대기 없이 내용 교체 + 진행 중 페이드를 끊고 알파 1로 + 타이머 재시작(generation 카운터로 이전 타이머·페이드 완료 처리가 새 표시를 내리지 않게 함).
- Clasp/UI/PressHUDView.swift: 화면 설계 7절 그대로(360×150, 모서리 22, 배경 #1C1C1E α0.86, 6행×4열 격자 셀 12×13 간격 3, 키 이름 26 bold / 앱 13 / 동작 12 / 결과 점+문구). 테두리·누른 칸 색 = 그 키 LED 색(없으면 #636366). 테두리 α는 실행됨 0.9, 나머지 0.35(화면 설계와 같음). 결과 문구·색: 실행됨(#30D158), 앱 실행 안 됨 · 동작 안 함(#8E8E93), 앱이 앞에 없음 · 동작 안 함(#FFD60A), 바인딩 없음(#8E8E93, 앱 "—"), 동작 미지정 · 동작 안 함(#8E8E93), 실행 실패 · 이유(#FF9F0A). 키 이름 없으면 "키 N"(N=Key ID, 화면 설계의 "키 17"과 같은 방식).
- Clasp/UI/PressHUDScreen.swift: `PressHUDScreenPicker`(순수: CG→AppKit 좌표 변환, 화면 선택)와 `FrontWindowLocator`.
  - 창 찾기: CGWindowListCopyWindowInfo(.optionOnScreenOnly, .excludeDesktopElements)는 앞→뒤 순서. 대상 앱 PID(NSRunningApplication.runningApplications(withBundleIdentifier:))가 소유한 layer 0, alpha>0, 한 변 64pt 이상인 첫 창. 읽는 값은 소유 PID·bounds·layer·alpha뿐이라 **화면 기록 권한 불필요**(창 제목·이미지만 권한 대상이라 쓰지 않음). 실행 확인: 권한을 따로 준 적 없는 상태에서 Xcode 창을 찾아 "창=있음" 로그.
  - 화면 선택 규칙: 창이 있으면 겹치는 넓이가 가장 큰 화면(동률이면 앞의 화면) → 창이 없거나 어느 화면과도 겹치지 않으면 마우스가 있는 화면 → 그것도 없으면 NSScreen.screens.first. 패널은 그 화면 frame의 중앙.
  - CG 좌표(위쪽 원점) → AppKit(아래쪽 원점): y = 기본 화면(screens[0]) 높이 − maxY.
- Clasp/UI/PressHUDConfig.swift: 상수 한 곳. 표시 1200ms(음량·밝기 HUD보다 약간 짧게, 연타해도 거슬리지 않고 읽을 만한 길이), 실패 2200ms(이유 문구를 읽도록), 페이드 0.25초. `PressHUDPolicy.shouldShow(pressHudEnabled, paused, settingsWindowOpen)`: 표시 여부 판단은 이 한 곳(순수).
- Coordinator: PressHUD 소유. emit에서 PressHUDPolicy 통과 시 표시. 실행 실패 알림은 `!config.ui.pressHud`일 때만(표시가 켜져 있으면 표시가 대신하므로 중복 없음, P6a 주석대로). 일시 정지로 바꾸면 표시를 즉시 닫는다. 일시 정지 중에는 handleKey가 결과를 내보내지 않으므로(확인) 표시도 없다. settingsWindowOpen은 handleKey에서 이미 걸러지고 정책에도 들어 있다(P7a 연결 자리).
- KeyPressResult에 appBundleId 추가(Q6 창 찾기용). PressDecision.result가 채움.
- 메뉴바 "키 누름 표시" 토글(MenuBarContent) → `Coordinator.setPressHudEnabled`: 바꾸는 즉시 persist(BindingStore 원자적 저장). 저장 실패면 config가 그대로라 토글이 되돌아간다(실패는 configIssues·로그). 끄면 표시 중인 HUD도 닫는다.
- DEBUG 개발 메뉴 "키 누름 표시 미리보기": 결과 6종 + "실행됨(최전면 앱 창 기준 화면)". 근거: 키패드를 누를 수 없는 환경에서 표시·화면 선택·최전면 불변을 눈·로그로 확인. 활성 장치의 실제 바인딩(첫 항목)·키 이름을 쓰고 지어낸 장치 데이터 없음. 바인딩 없음 미리보기는 바인딩에 없는 가장 작은 Key ID. ui.pressHud 설정과 무관하게 띄움. 표시 직후 100/500/1500ms에 NSWorkspace 최전면 앱을 로그.
- 테스트 PressHUDTests(7): 창이 있는 화면, 두 화면에 걸친 창은 넓은 쪽, 창 없음→마우스 화면, 창이 화면 밖→마우스, 모두 없음→nil, CG→AppKit 변환, 표시 정책 4조합. 화면 사각형은 임의의 예시값(장치 데이터 아님).

### 설계와 달라진 점
- 없음. 설계가 정하지 않은 부분의 해석: (1) 동작 미지정의 표시 문구는 화면 설계에 그림이 없어 "동작 미지정 · 동작 안 함"(회색)으로 정함. (2) 알림 조건을 `!pressHud`로만 둠: 표시가 켜져 있는데 설정 창이 열린 사이(Q7)에 끝난 실패는 표시도 알림도 없이 로그만 남는다(키 누름 시점에 이미 걸러져 거의 없는 경로). (3) 저장 시점: 8.6이 "일반 설정은 바꾸는 즉시 반영, Q4 저장 버튼은 키 편집 화면에만"이라고 하므로 Q4와 충돌 없음. 단 P7a에서 키 편집 draft가 있을 때도 이 토글은 draft와 무관하게 config.json의 ui만 바꾼다(persist는 현재 config 위에서 ui만 교체).

### 사용자 확인 필요 항목
- 실제 키패드 키를 눌러 HUD가 뜨고 대상 앱이 최전면으로 남아 동작이 실행되는지(Lightroom Classic·Logic Pro).
- 전체 화면 앱 Space 위에 뜨는지, 다른 Spaces·두 번째 화면에서 대상 앱 창 쪽에 뜨는지(여기서는 단일 Space·한 화면에서 layer 25와 화면 선택 로그만 확인).
- 화면 모양(스크린샷 권한이 없어 눈으로 못 봄: `screencapture` 실패) — 메뉴바 > 개발 (DEBUG) > 키 누름 표시 미리보기에서 6종을 보고 화면 설계와 같은지.
- 표시 시간(1.2초/실패 2.2초)·페이드(0.25초) 값이 적당한지(PressHUDConfig.swift).

### 다음 단계로 넘길 것
- P7a: 설정 창 열림/닫힘 때 `Coordinator.settingsWindowOpen` 설정(HUD는 이미 정책에서 처리). 일반 설정 화면에 키 누름 표시 토글을 같은 `setPressHudEnabled`로 연결(8.6).
- 제안 ②(실행해 보기)가 생기면 DEBUG 미리보기·KeyPressResult 재사용 가능.

### 검증 결과
- 2026-11-26 P6b-review-1: 통과(b4b67a6). 차단·주요 없음, 경미 2건(설정 창 열린 사이 실패 알림 경로는 P7a에서, 모양·전체 화면·다중 화면은 사용자 확인). 빌드·테스트 성공

### 사용자 확인 결과
- 2026-11-26 사용자 확인 1~5 모두 정상(사용자 보고)
  - 1. 다른 앱에서 타이핑 중 키패드 키를 눌러도 타이핑이 끊기지 않음(패널이 포커스를 가져가지 않음)
  - 2. 다중 화면: 대상 앱 창이 있는 화면 가운데, 대상 앱이 꺼져 있으면 마우스가 있는 화면(Q6)
  - 3. 전체 화면 앱 위에서도 표시됨
  - 4. 결과 6종 표시 확인(실행됨, 앱이 앞에 없음, 앱 실행 안 됨, 바인딩 없음, 동작 미지정, 실행 실패)
  - 5. 표시 직후 같은 키를 다시 눌러도 동작 실행됨(대상 앱이 최전면으로 남음, D2)
- 표시 시간 1.2초 / 실행 실패 2.2초 / 페이드 0.25초는 기본값 그대로 둔다(사용자 조정 요청 없음)
- P6b 사용자 확인 완료

## P7a 설정 창: 키 편집 기본

### 시작 커밋
8025a28

### 한 일
- 새 파일: Domain/{LEDColors, KeyEdit, SettingsDraft}.swift, UI/{AppCatalog, SettingsModel, SettingsWindowTracker, KeyGridView, KeyEditorView, ActionEditorView}.swift, UI/SettingsView.swift(교체), ClaspTests/SettingsDraftTests.swift(18개). 수정: Coordinator(settingsWindowOpen 연결·onKeyFound·saveKeyEdits·실패 알림 조건), ClaspApp(SettingsView 인자), KeystrokePlan(KeyCodeTable.name(forKeyCode:) 역조회).
- 화면: 기존 `Settings` 장면 유지(메뉴바 "설정…"이 NSApp.activate로 앞으로 가져옴). 상단(키 배치 · 장치 이름·연결 상태 · 비활성 "장치 관리…/앱 플러그인…/일반…" — P7c/P7e/P7d 자리) / 좌측 6×4 격자(KeyLayout 지그재그 그대로, 행·열 → Key ID 역표) / 우측 키 하나 편집 / 하단(저장하지 않은 변경 있음, 취소, 저장).
- 칸 상태(화면 설계 9절, `CellInfo.make` 순수 함수): 빈 키 = "비어 있음"(이름만 있으면 이름은 표시, 색 막대·LED 표시 없음) / 앱+동작 = 앱·동작 요약, 우상단 "LED 켬/끔"(6.3: 바인딩+동작+앱 실행 중일 때만 켬), 좌하단 설정 색 막대, 앱이 실행 중이면 그 색으로 옅게(α0.18) / 앱+동작 없음 = "동작 미지정", LED 끔(Q1) / 선택 = 파란 테두리 / 키 찾기 = 초록 점선(1.2초) / 앱 미설치(NSWorkspace.urlForApplication == nil, 실행 중이면 설치로 봄) = 주황 "앱 미설치". 칸은 draft 기준이라 편집 중 "저장하면 이렇게 된다"를 보여 준다(LED 실제 쓰기는 저장 전까지 없음).
- 우측 편집: 키 이름(D9) / 대상 앱 / LED 색 / 동작 종류 4개 세그먼트(동작 없음·키 조합·키 순서·메뉴) + 편집 영역 / "바인딩 삭제" / "실행해 보기"(비활성 자리). 앱을 고르기 전에는 LED 색·동작 영역이 비활성(바인딩은 앱을 고르면 생김).
- 대상 앱(8.3): 팝오버에 ① 실행 중인 앱(NSWorkspace.runningApplications 중 activationPolicy .regular, Clasp 자신 제외) ② 설치된 앱 ③ "다른 앱 선택…"(NSOpenPanel .application). 검색 필드. 이름·아이콘 표시, 저장은 `AppRef{bundleId, name}`. 목록은 팝오버를 열 때 한 번 조회(폴링 없음).
  - 설치 앱 조회 방법: **Spotlight NSMetadataQuery**(`kMDItemContentTypeTree == 'com.apple.application-bundle'`, 범위 NSMetadataQueryLocalComputerScope)로 경로를 받고 Bundle로 Info.plist를 읽어 bundleId·이름을 얻는다(메인 밖에서). 근거: DocumentationSearch로 LaunchServices·NSWorkspace 문서를 찾았으나 "설치 앱 전체"를 돌려주는 공개 API를 찾지 못했고(문서 검색 결과 무관), SDK 헤더 LSInfo.h에도 LSCopyAllApplicationURLs가 없다(LSCopyApplicationURLsForBundleIdentifier는 번들 ID를 알아야 함, NSWorkspace.urlsForApplications(toOpen:)은 콘텐츠 유형별). 폴더를 직접 훑지 않으면서 하위 폴더·~/Applications까지 시스템 색인이 알고 있다. 실행 확인: 색인 501개 → 앱 안의 앱(경로에 ".app/")·LSBackgroundOnly 제외 405개. `mdfind`로 /Applications/Adobe Lightroom Classic/…, ~/Applications 하위가 색인에 있음 확인(목록 화면에서 Lightroom Classic이 나오는지는 사람 눈 확인 필요). 한계: Spotlight가 꺼져 있거나 색인에 없는 앱은 목록에 없다 → 실행 중 목록과 "다른 앱 선택…"으로 보완.
- LED 색: D10 팔레트 7색+4색(값은 표 그대로, `LEDPalette`) 스와치 + HEX 입력(`#` 허용, 6자리 16진 검사 — RGB(hex:)가 "+12345" 같은 부호 입력도 받아서 `HexColor.parse`로 따로 검사). 잘못된 HEX는 입력 칸 옆에 표시하고 저장 버튼을 막는다. "장치에서 미리보기"는 비활성 자리.
  - 기본값(D5): 새 바인딩을 만들 때 같은 앱의 다른 키가 있으면 그 색(같은 앱 = 같은 계열, D10), 없으면 "라벨이 잘 보이는 색" 7색 중 이 장치의 다른 바인딩이 쓰지 않는 첫 색(앱마다 다른 계열이라는 D10 전제), 모두 쓰였으면 첫 색(흰색 FFFFFF). 근거: 설계가 "기본값 하나를 개발 중 정한다"고만 했고, D10의 "앱마다 구분되는 색" 전제를 따르면 고정값 하나보다 낫다. 사용자가 팔레트·HEX로 바꾼다.
- 동작 편집: 키 조합 = "기록" 버튼 → 창 안 로컬 키 모니터(NSEvent.addLocalMonitorForEvents(.keyDown), 전역 아님·입력 모니터링 권한 불필요)가 다음 keyDown 하나를 받아 ⌘⌥⇧⌃ + 키로 기록, 그 키는 창에서 소비. Esc는 기록 취소. 지원 키 = KeyCodeTable의 영문자 a~z·숫자 0~9뿐이고 그 밖(Return·F키·Space·기호 등)은 거부하고 "지원하지 않는 키입니다" 안내. 키 순서 = 단계 추가·삭제·▲▼ 순서 이동(드래그 대신), 단계별 기록, 2단계부터 지연(ms) 입력(빈 칸 = 기본 200, 첫 단계 0; 0~10000 정수 아니면 저장 막음). 메뉴 = 단계별 제목 텍스트 칸(추가·삭제), "앱 메뉴에서 고르기"는 비활성 자리. 종류별 편집값을 따로 들고 있어 종류를 바꿨다 돌아와도 입력이 남는다. 미완성(예: 조합 미기록)이면 저장 시 동작 미지정으로 저장되고 영역 아래 주황 안내가 뜬다.
- draft·저장·취소·닫기(Q4): 창이 보이게 되면 현재 config에서 `SettingsDraft`(활성 장치 keys/bindings 사본 + 기준본) 생성, 편집은 `KeyEdit` → `draft.apply`로만. "저장" → `Coordinator.saveKeyEdits`: 현재 config 위에 **해당 장치의 keys/bindings만** 교체해(`draft.applied(to:)`) BindingStore 원자적 저장 → config 교체 → `ledSync.updateBindings`(전체 동기화) 순. 실패하면 config·LED 그대로. ui·pause·led·다른 장치·rejected*·모르는 필드(extra)는 저장 시점의 현재 값을 그대로 둔다(메뉴바 토글이 draft 이후에 바뀌어도 덮어쓰지 않음, 단위 테스트). "취소" = draft를 기준본으로. 창 닫기(빨간 버튼·⌘W): NSWindow delegate를 감싼 `CloseGuard.windowShouldClose`가 변경이 있으면 시트로 저장/저장 안 함/취소를 묻는다(저장이 실패하거나 입력 오류면 창을 연 채 둠). 창이 닫히면 draft를 버리고 다시 열면 현재 config에서 새로 만든다. 이름을 비우면 keys 항목 삭제, "바인딩 삭제"는 바인딩만 지우고 keys 이름은 남김(D9, 6.1).
- settingsWindowOpen 추적: `SettingsWindowTracker`(NSViewRepresentable)가 NSWindow 알림을 직접 본다. 기준 = `NSWindow.isVisible`. 보이게 됨(didBecomeKey·didDeminiaturize에서 isVisible 확인) → true, 최소화 → false(draft 유지), willClose → false(draft 버림). SwiftUI onAppear/onDisappear는 Settings 창을 닫았다 다시 열 때 일관되지 않아 쓰지 않았다. 다른 창에 가려진 경우(occlusion)는 열림으로 본다(닫은 게 아니고 키 찾기는 계속 유효). 실행으로 로그 "설정 창 열림(키 찾기 켬)/닫힘(키 찾기 끔)"과 다시 열기를 확인.
- 키 찾기(Q5): Coordinator.handleKey가 일시 정지가 아니고 settingsWindowOpen이면 동작·키 누름 표시 없이 `onKeyFound(keyID)` 호출 → SettingsModel이 그 칸을 선택하고 1.2초 초록 점선. 일시 정지 중에도 키 찾기는 한다(사용자 결정: Q3가 막는 것은 동작 실행·표시).
- 권한 배너: AXIsProcessTrusted false면 상단에 "손쉬운 사용 권한이 없어 동작 실행과 원래 키 입력 차단이 되지 않습니다"와 "시스템 설정 열기"(x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility). 다시 확인은 창이 열릴 때(tracker onShown)와 NSApplication.didBecomeActiveNotification에서만(폴링 없음).
- P6b 경미 사항(설정 창이 열린 사이 끝난 실행 실패): 설정 창이 열려 있으면 키는 동작을 시작하지 않으므로 이 경로는 "창을 열기 전에 시작한 keySequence가 창이 열린 뒤 실패로 끝나는" 경우뿐이다. 그때 HUD는 Q7로 안 뜨니 알림이 필요하다고 판단해, 실패 알림 조건을 "HUD가 표시되지 않았고 일시 정지가 아닐 때"로 바꿨다(기존 `!pressHud`와 합침). 이제 표시도 알림도 없이 사라지는 경로는 일시 정지 중에 끝난 실패(Q3: 표시 없음)와 로그뿐이다.

### 설계와 달라진 점
- 없음. 설계가 정하지 않은 부분의 해석: (1) [사용자 결정으로 수정됨, P7a-review-1] 키 하나 편집에도 Q2 적용: 동작이 있는 키의 대상 앱을 다른 bundleId로 바꾸면 확인("대상 앱을 바꾸면 이 키의 동작이 지워집니다")을 띄우고, 확인 → 동작 미지정 + 앱 변경, 취소 → 앱 변경도 취소(draft에만 반영). (2) 칸·편집 영역의 LED·상태는 draft 기준. (3) [사용자 결정으로 수정됨] 키 찾기는 일시 정지 중에도 한다(설정 창이 열려 있으면 handleKey가 일시 정지 검사보다 먼저 onKeyFound를 부름. 동작·표시는 없음). (4) 동작 종류에 "동작 없음"(Q1) 세그먼트 추가(화면 설계 8절은 3개).

### 사용자 확인 필요 항목
- 앱을 실행해 설정 창 모양이 화면 설계(3·5·8·9절)와 같은지(스크린샷을 못 찍어 눈으로 못 봄; UI 요소 목록으로 구성만 확인).
- 실제 키패드 키를 눌러 설정 창에서 해당 칸이 선택되고(초록 점선) 동작이 실행되지 않으며 키 누름 표시가 안 뜨는지.
- 대상 앱 목록에 Lightroom Classic(/Applications/Adobe Lightroom Classic/)이 설치 앱으로 나오는지, "다른 앱 선택…"이 되는지.
- 키 조합 기록(⌘B 등 기록, 지원하지 않는 키 안내), 키 순서 단계 추가·삭제·순서·지연, 메뉴 경로 입력 → 저장 → 실제 키로 동작하는지.
- 손쉬운 사용 권한을 끈 상태의 배너(이 Mac은 허용 상태라 확인 못 함). 앱 활성화 때 배너가 사라지는지.
- 변경 후 창 닫기 시 저장/저장 안 함/취소 질문(⌘W 포함).

### 다음 단계로 넘길 것
- P7b: 여러 키 선택·일괄 지정(D8), Q2 확인, DevMenu(DEBUG) 제거. SettingsModel.selectedKey를 집합으로 넓히면 되고, draft.apply는 키 단위라 재사용 가능.
- P7c: "장치 관리…" 자리, 장치 표시 드롭다운(지금은 활성 장치 이름만).
- P7d: "일반…" 자리, 키 누름 표시 토글 연결(`Coordinator.setPressHudEnabled`).
- P7e: "실행해 보기"·"앱 메뉴에서 고르기"·"장치에서 미리보기" 자리(KeyEditorView/ActionEditorView에 비활성 버튼). draft.work를 그대로 실행 입력으로 쓸 수 있다.
- 종료 시 저장 질문(P7a-review-1 주요 3): applicationShouldTerminate에서 draft 변경이 있으면 설정 창을 앞으로 내고 같은 시트(저장/저장 안 함/취소)를 띄운다. 취소·저장 실패면 종료 취소(reply false), 저장·저장 안 함이면 기존 종료 흐름(24키 끄기 → shutdown). 변경이 없으면 기존대로.
- 알려진 한계: 이 환경에서는 osascript로 Clasp를 앞으로 가져오지 못해 키 입력·텍스트 입력은 직접 시험하지 못했고(AX 버튼 누름·값 읽기만) 키 조합 기록 모니터는 사람이 확인해야 한다.

### 검증 결과
- (구현 직후) 빌드·테스트(CLAUDE.md 명령) 성공, Swift 6 경고 없음. 단위 테스트 SettingsDraftTests 18개 추가(draft 변경 감지·되돌리기, 이름 규칙, 바인딩 삭제, 저장 범위(ui/pause/rejected/extra 보존), 칸 상태, 기본 색, HEX 검증, 동작 편집값 왕복, 키 기록 변환).
- 실행 확인(2026-11-27, Debug, 시작 전 config.json 백업): 메뉴바 "설정…" → 창 열림·"설정 창 열림(키 찾기 켬)" 로그. 격자·우측 편집·하단 요소 목록 확인. Key 0 색 스와치를 AX로 눌러 draft만 바꿈 → "저장하지 않은 변경 있음" 표시, config.json 해시 그대로. "취소" → 색 00E5FF로 복귀, 파일 그대로. 다시 편집 후 "저장" → 로그 "설정 저장", "동기화 요청(전체): 바인딩 변경", "키 편집 저장: 바인딩 4개", 백업 대비 diff는 Key 0 ledColor 한 줄뿐(나머지 보존). 변경 후 닫기 → 시트(저장/저장 안 함/취소), 취소 → 창 유지, 저장 안 함 → 닫힘·파일 변화 없음, 다시 열면 저장된 값. 설치 앱 조회 로그 "색인 501개 중 목록 405개".
- 확인 뒤 config.json을 백업 그대로 복원(해시 일치), Clasp 종료.

### 수정 1 (P7a-review-1)
- 일시 정지 중 키 찾기: Coordinator.handleKey 순서를 설정 창 검사 → 일시 정지 검사로 바꿈.
- 키 하나 편집 Q2: `KeyEdit.appChangeClearsAction`/`replaceApp`(순수, AppChangeTests 4개), SettingsModel.requestApp/pendingApp, KeyEditorView 확인 알림.
- 종료 시 저장 질문: `SettingsModel.askBeforeLeaving`(창 닫기와 공유), `confirmTermination`, ClaspAppDelegate. 실행 확인: 변경 후 종료 요청 → 시트, 취소 → 계속 실행, 다시 종료 → 저장 안 함 → 종료·config.json 변화 없음. Q2 알림·일시 정지 중 키 찾기는 실제 조작 못 해 사용자 확인 필요.
- 2026-11-27 P7a-review-1: 수정 필요. 사용자 결정: 일시 정지 중에도 키 찾기는 한다, 키 하나 편집에도 Q2(앱을 바꾸면 확인 후 동작 지움)를 적용한다. Q4 빈틈: 종료(Cmd+Q) 때 저장 질문 없음
- 2026-11-27 P7a-review-2: 통과(d873e10). 세 가지 모두 반영. 테스트 성공

### 사용자 확인 결과
- 2026-11-27 사용자 확인 1~4 정상(사용자 보고)
  - 1. 빈 키에 키 이름·Lightroom Classic·색·메뉴 동작을 넣고 저장 → 실제 키로 실행되고 LED 켜짐
  - 2. 취소로 되돌아감, 저장하지 않고 닫을 때 질문
  - 3. 설정 창을 연 채 키를 누르면 칸만 선택, 동작·키 누름 표시 없음
  - 4. 대상 앱 목록에 Lightroom Classic(하위 폴더 설치) 나옴
- 사용자가 알린 문제: 설정 창의 위·아래가 절반 가량 잘려 보이지 않음(화면 2560×1440 기준) → 수정 진행(P7a-review-3)

### 수정 2 (P7a 사용자 확인: 설정 창 위·아래 잘림)
- 원인(AX로 확인): 창이 960×672로 열렸는데 하단 "저장" 버튼 위치 y가 창 하단(1127)보다 아래(1116+24)였다. `.frame(minHeight: 640)`가 내용(상단 바 + 격자 6행 544 + 안내 + 하단 바 ≈ 700)보다 작았고 Settings 장면 창은 내용 크기로 정해져 늘릴 수 없어 넘친 부분이 잘렸다.
- 수정: 창 높이를 contentSize 방식(`.windowResizability(.contentSize)`)의 내용 최소 높이로 정해지게 하고 중간 영역(격자+편집)의 `minHeight = idealHeight`(격자 6행·간격·안내·여백 = 612)로 둬서 상단 바·하단 바가 항상 창 안에 들어가게 했다. 격자도 ScrollView에 넣고(폭 600), 화면이 낮아 안 들어가면 `NSScreen.main.visibleFrame.height - 260`으로 최소 높이를 줄여 격자·편집 영역이 스크롤되게 했다. 기능은 그대로.
- 확인(2026-11-27, 화면 5120×1440 좌표): 창 960×733(y 455~1188), 좌측 영역 612(531~1143, 칸 23 하단 1100 < 1143이라 스크롤 없음), "취소/저장" 버튼 y 1154~1178 = 창 안, "키 배치" 상단 바 y 499 = 창 안. 1440×900급 화면에서는 줄어든 높이로 스크롤되는 경로를 코드로만 두었고 실제로 시험하지 못함. 빌드·테스트 성공, config.json 변화 없음.
- 2026-11-27 P7a-review-3: 통과(5f965de). 설정 창 잘림 수정(contentSize, 중간 영역 최소 높이 = 격자 6행 높이, 낮은 화면이면 스크롤). 사용자 재확인 필요. 태그 P7a-pass를 이 커밋 뒤로 옮김
- 2026-11-27 사용자 재확인: 설정 창 위·아래가 잘리지 않고 정상 표시(5f965de 빌드). P7a 사용자 확인 완료

## P7b 여러 키 일괄 지정

### 시작 커밋
ad21184

### 한 일
- 선택: 일반 클릭 = 한 칸, ⌘-클릭 = 추가·제거(마지막 1칸은 못 뺌), 드래그 = 사각형 범위(⌘로 시작하면 기존 선택에 더함). 격자 전체에 DragGesture(minimumDistance 0) 하나를 걸고 좌표로 칸을 계산(`KeyGridGeometry`). 키 찾기(Q5)는 `select`라 항상 한 칸만 선택.
- 우측: 선택이 2칸 이상이면 `BulkEditorView`: "N개 키 선택됨" / "키 16, 17, …" / 대상 앱(8.3 목록 그대로) / LED 색(D10 팔레트 + HEX) / "장치에서 미리보기"(자리, 비활성) / "선택한 키에 적용" / 규칙 안내 문구. 키 이름·동작 없음.
- "여러 값": 선택 키의 앱(bundleId)·색(HEX)이 서로 다르면 앱 칸과 HEX 칸 자리표시에 "여러 값". 바인딩이 없는 키는 "없음" 값으로 세어 다른 값과 섞이면 여러 값. 입력하지 않은 항목은 키별 원래 값 유지.
- 적용(draft만, Q4): `SettingsDraft.applyBulk`. 바인딩 없는 키 + 앱 → 새 바인딩(동작 미지정, 색 = 입력 색 또는 P7a 기본 색 규칙). 바인딩 있는 키 → 앱·색 중 입력한 것만 바꿈. 같은 앱이면 동작·앱 이름 그대로. 적용 뒤 입력을 비움(패널은 draft 값을 다시 보여 줌).
- 바인딩 없는 키에 색만 넣는 경우: 바인딩은 앱 없이 만들 수 없으므로(6.1 app 필수) 그 키는 건너뛰고, 패널에 "바인딩이 없는 키 N개는 대상 앱을 정하지 않으면 색이 적용되지 않습니다"를 미리 표시. 설계와 충돌 없음.
- Q2: 앱 입력이 있고, 그 앱이 다른 bundleId이면서 동작이 있는 선택 키가 1개 이상이면 확인 대화상자("대상 앱을 바꿀까요?" / "선택한 N개 키 중 M개에 동작이 지정되어 있습니다. 대상 앱을 <앱>(으)로 바꾸면 이 K개 키의 동작이 지워집니다. (지운 키는 동작 미지정 상태가 되고 LED가 꺼집니다)" / 취소·바꾸기). M = 동작이 있는 선택 키 수, K = 실제 지워질 키 수(같은 앱인 키는 안 지워져 다를 수 있음; 화면 설계는 둘을 같은 수로 그림). 바꾸기 → 해당 키만 동작 지우고 앱·색 적용, 취소 → 아무것도 적용 안 함. 같은 앱 재지정·색만 바꿈은 확인 없음.
- 저장은 키별 바인딩 그대로(그룹·영역 데이터 없음).
- 파일: Domain/BulkEdit.swift(신규), Domain/SettingsDraft.swift(applyBulk), UI/BulkEditorView.swift(신규), UI/SettingsModel.swift(selectedKeys, 일괄 상태), UI/KeyGridView.swift, UI/SettingsView.swift, ClaspTests/BulkEditTests.swift(신규, 12개).

### 설계와 달라진 점
- 없음. Q2 문구의 M(동작이 있는 키 수)과 지워질 키 수를 구분해 적음(위 참고).

### 사용자 확인 필요 항목
- 실제 조작(이 환경에서는 못 함): ⌘-클릭 추가·제거, 드래그 범위 선택, 일반 클릭으로 한 칸 복귀, 키패드 키를 누르면 여러 선택이 해제되고 그 칸만 선택되는지.
- 일괄 패널 모양(화면 설계 4절), "여러 값" 표시, 적용 → "저장하지 않은 변경 있음" → 저장·취소·닫기 질문.
- Q2 대화상자 문구와 취소(변화 없음)/바꾸기(동작 지움, LED 꺼짐).
- 빈 키 여러 개에 앱+색 적용 → 저장 → 칸에 "동작 미지정"으로 표시.

### 다음 단계로 넘길 것
- DevMenu(DEBUG) 제거는 P7b 범위로 적혀 있었으나 이번 지시에 없어 하지 않음.
- 일괄 패널의 "장치에서 미리보기"는 자리만(P7e).

### 검증 결과
- (구현 직후) 빌드·테스트 성공, Swift 6 경고 없음. BulkEditTests 12개 추가(사각형 범위·좌표→칸·토글, 여러 값, 새 바인딩/기본 색, 색만·앱만 적용, Q2 대상 계산, 확인 후 지우기, 같은 앱 재지정).
- 실행 확인: 못 함. 테스트 호스트로 뜬 Clasp 프로세스(PID 7748)가 종료되지 않아(kill -9도 안 먹음) 새로 실행해 설정 창을 볼 수 없었다. config.json 해시는 작업 전후 동일(ef2ee2e9...). 사용자 확인이 필요하다.
- 2026-11-27 P7b-review-1: 통과(40f1759). 차단·주요 없음. 경미: Xcode 디버거에 붙은 Clasp 프로세스가 남음(사용자가 Xcode에서 정지), DevMenu 정리는 P7e, 화면 조작 시험은 사용자 확인

### 사용자 확인 결과
- 2026-11-27 사용자 확인 1·2 정상(사용자 보고)
  - 1. 빈 키 4개에 앱과 색을 한 번에 넣고 저장 → 동작 미지정이라 LED 꺼짐
  - 2. 동작이 있는 키를 섞어 다른 앱으로 바꾸면 확인 대화상자가 뜨고, 확인하면 동작이 지워짐(Q2)
- P7b 사용자 확인 완료

## P7c 장치 선택 화면

### 시작 커밋
4fb5dcc

### 사용자 결정 (시작 전, 2026-11-27)
- 다른 장치로 바꿀 때 이전 장치(연결돼 있으면)의 LED: D6(종료 시)과 같이 24키에 000000을 쓴 뒤(Save 없음) 연결을 닫고, 새 장치를 연결해 전체 동기화한다

### 한 일
- 장치 선택 화면(설정 창 안, 화면 설계 2절): 좌측 "사용할 장치" 제목·설명, "인식된 장치" 목록(D11 기본 필터, "모든 HID 장치 보기" 토글, 행 = 제품명 / 제조사 · VID · PID / "사용 중" 배지, 기본 필터 안내). 우측 "선택한 장치"(제품명, 제조사, VID / PID, 시리얼 번호("없음 (보고하지 않음)" 또는 값), 인터페이스 "키보드 0x01/0x06 · 벤더 0xFF00/0x01"), 드라이버(SayoDevice 6x4F 하나, VID 0x8089/PID 0x0008이면 자동 제안 + "VID/PID가 6x4F와 같아 자동으로 제안됨", 다르면 "선택 안 함"에서 직접 고름), 응답 확인("다시 확인" + 결과, 실패 시 경고 문구 두 줄), 안내 문구 3줄. 하단 "취소"(선택된 장치가 있을 때만) / "이 장치 사용". 같은 식별 정보 2대 이상이면 경고(7장). 선택한 장치가 연결돼 있지 않으면 목록 위에 경고.
- 응답 확인 채널: 고른 장치의 벤더 인터페이스에만 F11 제품명 요청. 활성 드라이버가 같은 인터페이스를 이미 열고 있으면(IOHIDDevice 입력 콜백이 하나뿐이라 두 번 열면 서로 덮어씀) 그 채널로 요청을 다시 보낸다(`SayoDevice6x4F.confirmResponse`). 그 외에는 임시 채널을 열어 요청 1건을 보내고 곧바로 닫는다(`SayoDevice6x4F.probeResponse`). 장치·드라이버를 고르면 자동으로 확인하고, 다른 것을 고르면 이전 결과는 버린다. 목록의 다른 장치에는 아무것도 보내지 않는다. 열기 실패(0xe00002c5 포함)·응답 없음은 경고로 표시.
- 응답 실패 시 "이 장치 사용"을 누르면 "그래도 사용 / 취소" 시트로 한 번 더 묻는다(7장).
- 여는 곳: 설정 창 상단 장치 표시(버튼)와 "장치 관리…"(활성화). 선택된 장치가 없으면(activeDeviceId 없음 또는 장치 항목 없음) 키 편집 대신 항상 장치 선택 화면. 첫 실행: 메뉴바 아이콘(label) 뷰의 `.task`에서 선택된 장치가 없으면 `openSettings()`로 설정 창을 연다(메뉴 내용은 메뉴를 열기 전에는 만들어지지 않아 label에 둠).
- 같은 장치 판단과 새 항목(`DeviceSelection`, 순수): 기존 devices[].match와 대조(`DeviceIdentity.matches`: 시리얼 저장돼 있으면 VID+PID+시리얼, 없으면 VID+PID+제품명). 일치하면 그 항목을 activeDeviceId로(match·keys·bindings는 그대로, driver만 맞춤), 없으면 새 항목(id = "dev-N", N은 1부터 안 쓴 가장 작은 정수(읽지 못해 제외한 항목의 id도 피함), driver, match = 선택 장치의 식별 정보, keys/bindings 빈 배열). 이미 사용 중인 같은 장치·같은 드라이버면 전환하지 않음(응답 없음·열기 실패로 멈춰 있던 연결만 다시 시도).
- 전환 순서(`KeypadInputModel.useDevice`): ① 저장 선택 반영(BindingStore 원자적 저장, Q4 예외: 버튼으로 바로 실행; 저장 실패면 아무것도 바꾸지 않고 화면에 이유) → ② 이전 드라이버 onKeyEvent 해제 → ③ 이전 장치가 ready면 24키 000000(Save 없음; 연속 3건 실패하면 중단) → ④ 연결 닫기(드라이버 해제) → ⑤ Coordinator·LED 바인딩을 새 장치 것으로 → ⑥ `DeviceCatalog.match` 교체(EventSuppressor 대상 ID가 새 장치의 A·B 이벤트 서비스로 바뀜) → ⑦ 새 장치 연결(6.5) → 전체 LED 동기화 24키(일시 정지 중이면 끈 채, Q3). 전환 뒤 설정 창 편집본(draft)을 새 장치로 다시 만든다.
- 저장 안 한 키 편집(draft)이 있을 때 장치가 바뀌는 선택이면 먼저 저장 / 저장 안 함 / 취소로 묻는다(Q4, 기존 `askBeforeLeaving`).
- P3 임시 코드 제거: `KeypadInputModel.pickDefaultDeviceIfNeeded`(VID/PID로 dev-1 자동 저장)와 호출, `Coordinator.selectDevice`(임시 장치 선택 저장), `ClaspConfig.setActive`, SettingsView의 "선택된 장치가 없어 키를 편집할 수 없습니다" 문구, 상단의 자리 버튼 "P7c에서 제공" 도움말. 기존 config.json(dev-1, 시리얼 포함 match)은 `applyStoredSelection`으로 그대로 동작.
- 파일: 신규 ClaspDevice/{DriverCatalog, DeviceListing}.swift, Clasp/Domain/{DeviceSelection, KeypadInputModel+DeviceSelection}.swift, Clasp/UI/{DeviceChooserModel, DeviceChooserView}.swift, ClaspTests/DeviceSelectionTests.swift(7개), ClaspDeviceTests/DeviceListingTests.swift(5개). 수정 ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift(confirmResponse·probeResponse), Clasp/{ClaspApp, Coordinator/Coordinator, Coordinator/LEDSynchronizer(turnOffAndDetach), Domain/BindingStore(setActive 삭제), Domain/KeypadInputModel, UI/SettingsModel, UI/SettingsView, UI/DeviceDiagnosticsMenu(주석)}.swift. 삭제된 파일 없음.

### 설계와 달라진 점
- 없음. 설계 8.4·D11·7장 그대로. 한 번에 장치 1대만 쓰는 점, 응답 확인이 선택한 장치에만 가는 점 모두 유지.
- 선택 사항으로 정한 것: 화면이 열릴 때 사용 중인 장치만 미리 골라 둔다(그 외 장치는 사용자가 누르기 전에는 고르지 않으므로 확인 요청도 가지 않는다). 장치·드라이버가 정해지면 "다시 확인"을 누르지 않아도 한 번 자동으로 확인한다.

### 사용자 확인 필요 항목
- 장치 선택 화면 모양(화면 설계 2절과 대조), 상단 장치 표시·"장치 관리…"로 열고 "취소"로 돌아오기.
- 응답 실패 경고와 "그래도 사용" 확인: 6x4F가 아닌 장치(예: Magic Keyboard)를 목록에서 고르고 드라이버를 직접 "SayoDevice 6x4F"로 고르면 확인 요청이 가고 실패 경고가 나온다(실제로 시험하지 않음: 다른 장치에 요청을 보내지 않으려고 이 환경에서는 하지 않았다).
- 장치를 바꿀 때 이전 장치 LED가 꺼지고 새 장치가 동기화되는지: 이 환경에는 6x4F 한 대뿐이라 두 장치 사이 전환은 실제로 못 해 봤다(코드와 로그 경로로만 확인한 것은 같은 장치 선택 시 "전환하지 않음", 설정이 비었을 때 새 항목 만들기와 연결·LED 동기화).
- 저장 안 한 키 편집이 있을 때 장치 선택 → 저장/저장 안 함/취소 시트.

### 다음 단계로 넘길 것
- DeviceDiagnosticsMenu·DevMenu는 P7e에서 정리(이번에는 주석만 바꿈).
- 일시 정지 중 장치 전환의 LED(Q3)는 코드 경로(LEDSynchronizer paused)로만 확인.

### 검증 결과
- 빌드·테스트 성공(DeviceSelectionTests 7, DeviceListingTests 5 추가), Swift 6 경고 없음.
- 실행 확인(2026-11-27, Debug 빌드): (a) 기존 config.json 그대로 실행: 저장된 선택 장치 dev-1 로드 → 6x4F 연결, 응답 확인됨, LED 24/24 읽음, 전체 동기화 24키 성공. (b) config.json을 치우고 실행: "선택된 장치 없음: 설정 창을 장치 선택 화면으로 엶" 후 설정 창이 장치 선택 화면으로 뜸(후보 2개: Magic Keyboard, SayoDevice 6x4F). 6x4F 선택 → 드라이버 자동 제안, 임시 채널로 응답 확인됨(IOHIDDeviceOpen → 응답 → 채널 닫음), 시리얼 보고함(0379D034…) → "이 장치 사용" → devices에 dev-1 새 항목(driver sayodevice-6x4f, match 시리얼 포함, keys/bindings 빈 배열) 저장 → 연결·전체 동기화 성공 → 키 편집 화면으로 전환. "장치 관리…"로 다시 열면 "사용 중" 배지, 활성 드라이버 채널로 응답 확인됨, 같은 장치 "이 장치 사용"은 "전환하지 않음". 
- config.json은 시작 전에 백업(/tmp/clasp-bak/config.json)했다가 실행 확인 뒤 원래 경로로 복원. SHA-256 a39ecb58ebf4f36aa33a632efe8ff672c1610cc8464e72820699ad8af26e68f7이 작업 전·복원 후 같음(테스트 실행 뒤에도 같음). 실행한 Clasp는 종료함(종료 AppleScript가 먹지 않아 kill로 끝냈으므로 키 LED는 꺼진 채이고 Clasp를 다시 실행하면 동기화된다). Xcode 디버거에 붙은 이전 Clasp 프로세스(PID 8606)는 그대로 남아 있다(이전 단계부터).
- 2026-11-27 P7c-review-1: 통과(c9b4d7b). 차단·주요 없음. 메인 세션이 종료 경로를 직접 확인(PID 지정 terminate → 24키 끔 후 정상 종료). 두 장치 전환은 장치가 한 대라 미실행

### 사용자 확인 결과
- 2026-11-27 사용자 확인 1~3 정상(사용자 보고)
  - 1. config.json을 백업 후 지우고 실행 → 장치 선택 화면이 먼저 뜸(D11 첫 실행)
  - 2. SayoDevice 6x4F 선택 → 응답 확인됨 → "이 장치 사용" 후 키 편집 화면
  - 3. 백업한 config.json을 되돌림
- 두 장치 사이 전환·이전 장치 LED 끄기·응답 실패 경고는 장치가 한 대라 확인하지 않음(다른 장치가 생기면 확인)
- P7c 사용자 확인 완료

## P7d 일반 화면, 메뉴바 메뉴, 권한 흐름

### 시작 커밋
321f27b

### 한 일
- 일반 화면(GeneralSettingsView): 설정 창 "일반…" 활성화. 키 누름 표시(ui.pressHud)·로그인 시 실행·일시 정지 이어가기(pause.keepOnRelaunch). 저장 버튼 없이 즉시 반영·저장(Coordinator.setPressHudEnabled / 새 setKeepPauseOnRelaunch → persist). 메뉴바 "키 누름 표시"와 같은 config 값을 읽어 한쪽에서 바꾸면 다른 쪽도 바뀜
- 로그인 시 실행(LoginItemModel): SMAppService.mainApp register/unregister, 설정 파일에 두지 않음, 앱이 스스로 등록하지 않음. 화면을 열 때 status 읽음. notRegistered/enabled/requiresApproval(로그인 항목 열기 버튼)/notFound 표시, 실패는 화면·ui 로그
- 권한 흐름: KeypadInputModel.recheckPermissions(trigger:) — 트리거는 메뉴 열림·앱 활성화(didBecomeActive)·설정 창 표시·장치 목록 변화(모두 이벤트, 폴링 없음). 마지막 탭 생성 시도 때와 권한 상태(AXIsProcessTrusted, IOHIDCheckAccess(ListenEvent), CGPreflightListenEventAccess)가 달라졌을 때만 탭을 다시 만든다(TapRetryPolicy 순수 함수). 권한 없는 동안 반복·로그 반복 없음. 시작 시 권한 상태 로그 유지 + 탭 시도 결과 로그, 입력 차단 상태가 바뀔 때만 로그
- 메뉴바 메뉴(8.1·화면 설계 1절): 장치 이름·연결 상태, 입력 차단 상태, (권한 없음이면 안내 2줄+"시스템 설정 열기…"), 일시 정지 안내, 경고 줄(중복 장치·쓰기 에코 경고·설정 파일 문제), 키 누름 표시, 일시 정지/다시 시작, 설정…, "Clasp 종료"
- 아이콘 4상태(MenuBarStatus 순수 함수, 테스트): 우선순위 경고 > 일시 정지 > 장치 미연결 > 평상시. 경고 = 손쉬운 사용 권한 없음 / 탭 생성 실패·비공개 심볼 없음 / 쓰기 에코 실패 / 설정 파일 문제 / 같은 장치 2대 이상. 입력 차단을 DEBUG에서 일부러 끈 상태는 경고 아님. 심볼: keyboard / keyboard.badge.ellipsis / exclamationmark.triangle / pause.circle
- 개발용 항목은 #if DEBUG "개발" 하위 메뉴로 이동(손쉬운 사용 요청, 장치 진단·LED 시험, 이벤트 서비스 ID, 입력 차단·진단 로그 토글, 키 누름 표시 미리보기, 메뉴 구조 덤프). KeypadInputModel의 진단 메소드·setBlocking·setDiagnostics·-ClaspCaptureP3, AccessibilityPermission.request도 DEBUG. Release에서는 blockingEnabled가 항상 true(D1-R1)

### 설계와 달라진 점
- 권한 변화 감지는 이벤트 기반(메뉴 열림·앱 활성화·설정 창 표시·장치 변화)만 쓴다. 문서화된 권한 변경 알림은 DocumentationSearch에서 찾지 못했다. 한계: 시스템 설정에서 허용한 직후에는 Clasp가 활성화되거나 메뉴를 열기 전에는 알 수 없다(그 사이 입력 차단 안 됨). 비공식 분산 알림(com.apple.accessibility.api)은 문서화되지 않았고 이 OS에서 오는지 확인하지 못해 쓰지 않았다. 이전과 달라진 점: 메뉴 열림에 더해 앱 활성화·설정 창 표시·장치 변화가 트리거이고, 권한 상태가 안 바뀌면 재시도하지 않는다
- 메뉴에는 "시스템 설정 열기…"만 둠(화면 설계 C). 권한 프롬프트 요청은 DEBUG 개발 메뉴에만 남김. 한 번도 프롬프트가 뜬 적 없는 빌드는 시스템 설정 목록에 Clasp가 없을 수 있다([미확인], P0에서는 프롬프트로 허용함)
- 메뉴 "종료" 문구를 화면 설계대로 "Clasp 종료"로 바꿈

### 사용자 확인 필요 항목
- 1. 로그인 시 실행 켜기: 일반 화면 토글을 켜고 상태가 "켜짐"(또는 승인 필요)으로 나오는지, 시스템 설정 > 일반 > 로그인 항목에 Clasp가 생기는지. 실측에서 등록 전 status가 notFound로 나왔다(Debug 빌드, DerivedData 경로). 이게 정상인지는 [미확인]이라 켠 결과를 보고 알려 주세요. 끄면 해제되는지도
- 2. 키 누름 표시·일시 정지 이어가기 토글 후 재실행해도 유지되는지, 메뉴바 항목과 같은 값인지
- 3. 손쉬운 사용 권한을 끈 상태로 실행: 아이콘이 경고 모양, 메뉴에 "손쉬운 사용 권한 필요", 설정 창 배너. 시스템 설정에서 허용한 뒤 Clasp를 클릭하거나 메뉴를 열면 재실행 없이 "입력 차단 동작 중"이 되는지(이 환경에서 권한을 끌 수 없어 실제로는 시험하지 않음)
- 4. 입력 모니터링 권한이 필요한지(F13, 설계 5.4): 위 3의 상태에서 손쉬운 사용만 허용했을 때 탭이 만들어지는지, 입력 모니터링 요청 창이 따로 뜨는지(앱은 입력 모니터링을 요청하지 않는다)

### 다음 단계로 넘길 것
- 앱 플러그인 버튼은 자리만(P7e). 제안 ①②③은 P7e

### 설계와 달라진 점

### 사용자 확인 필요 항목

### 다음 단계로 넘길 것

### 검증 결과
- 빌드·테스트 성공(MenuBarStatusTests 추가), Release 구성 빌드 성공, Swift 6 경고 없음
- Release 바이너리 문자열 검사(grep -a): "LED 시험", "메뉴 구조 덤프", "키 누름 표시 미리보기", "진단 로그", "손쉬운 사용 권한 요청", "장치 정보", "개발", ClaspCaptureP3, previewPressHud 모두 0건. Debug 빌드에는 모두 있음. "시스템 설정 열기", "손쉬운 사용 권한 필요"는 Release에도 있음
- 실행 확인(Debug, System Events로 조작): 메뉴 항목 = 장치 줄, 입력 차단 줄, 키 누름 표시, 일시 정지, 개발, 설정…, Clasp 종료. 일반 화면에서 키 누름 표시·일시 정지 이어가기 토글 즉시 config.json 반영(로그 "키 누름 표시 끔/켬", "일시 정지 이어가기 끔"), 메뉴 바로가기 값과 연동(메뉴에서 켜면 화면 토글 1). 로그인 항목 상태 읽음(notFound 표시, 등록하지 않음). 시작 로그 예: `권한 상태(시작): AXIsProcessTrusted=true IOHIDCheckAccess(ListenEvent)=0 CGPreflightListenEventAccess=true` → `이벤트 탭 시작` → `이벤트 탭 시도 결과(시작): active`. 권한 없음 경로는 실행 확인 못 함(순수 함수 테스트만)
- config.json 백업 후 복원, SHA-256 a39ecb58...68f7 작업 전·후 같음. 실행한 Clasp는 "Clasp 종료" 메뉴로 종료(PID 지정 확인)
- 2026-11-27 P7d-review-1: 통과(7ac47c6). 차단·주요 없음. 메인 세션이 Release 바이너리 심볼로 개발 메뉴 제거 확인. 경미 3건(권한 허용 직후 감지 한계, Release 권한 프롬프트 없음, 로그인 항목 notFound)은 사용자 확인 1·4에서 본다

### 사용자 확인 결과
- 2026-11-27 사용자 확인 1~4 수행(사용자 보고 "모두 확인"). 이후 사용자가 "LED가 하나도 안 켜진다"고 알림 → 메인 세션 로그 분석:
  - 확인 4에서 권한을 초기화한 뒤 시작(23:54:21): AXIsProcessTrusted=false, IOHIDCheckAccess(ListenEvent)=1(거부), CGPreflightListenEventAccess=false. 이벤트 탭 생성 실패
  - 같은 시각 `IOHIDDeviceOpen 실패 0xe00002e2`(kIOReturnNotPermitted): 키패드 벤더 인터페이스(B)를 열지 못함 → LED 쓰기·키 리포트 수신 불가
  - 23:54:45 메뉴를 열자 손쉬운 사용 true(입력 모니터링은 계속 1)로 이벤트 탭 active → 입력 차단은 재실행 없이 시작됨
  - 이후 장치 열기를 다시 시도하지 않아 연결되지 않은 상태가 이어짐(일시 정지/해제 동기화도 쓸 장치 없음)
  - 결론(F13 관련): 이벤트 탭(입력 차단)은 손쉬운 사용만으로 된다. 키패드 열기(IOHIDDeviceOpen, LED·키 리포트)에는 입력 모니터링 권한이 필요하다
  - 현재 코드의 빈 곳: 입력 모니터링을 요청하지 않음(요청 창 없음), 0xe00002e2를 권한 문제로 안내하지 않음, 권한이 생겨도 장치 열기를 다시 시도하지 않음
  - 참고: 장치가 연결돼도 지금 config.json 기준으로는 LED가 모두 꺼지는 것이 정상이다(Lightroom·Logic 미실행, Finder 키 8~11은 동작 없음)
- 처리 방식은 설계 5.4 변경 사항이라 Chat 대화방에서 정한다(입력 모니터링 요청 여부, 권한 안내·아이콘 경고 포함, 권한이 생기면 다시 열기)

## P7e 제안 ①~③: 앱 메뉴에서 고르기, 실행해 보기, 장치에서 미리보기

### 시작 커밋
aae8fdd

### 한 일
- ① 앱 메뉴에서 고르기: `MenuTreeBuilder`(순수, Domain/MenuTree.swift)가 MenuNavigator로 트리를 만들고 `MenuTreeReader`(AX, @concurrent)가 읽는다. 시트(`MenuPickerView`/`MenuPickerModel`)에 계층 목록, "다시 읽기", "5초 뒤 읽기"(그 사이 사용자가 대상 앱을 앞에 둠). 직접 입력 유지. 대상 앱 미실행·손쉬운 사용 없음이면 버튼 비활성+이유 표시. 대상 앱을 활성화하지 않음. DevMenu의 메뉴 구조 덤프와 DevMenuModel 제거(MenuDumper는 테스트가 써서 남김)
- ② 실행해 보기: `TrialRunner`(Coordinator/TrialRunner.swift)가 대상 앱 활성화(`NSApp.yieldActivation(to:)` + `NSRunningApplication.activate()`) → 최전면 확인(2초 한도, 50ms 간격) → 150ms 여유 → 기존 ActionExecutor(최전면 확인 포함). 결과(실행됨/실패 이유)를 설정 창 우측 하단에 표시. 가능 여부는 `TrialRunPolicy`(순수)
- ③ 장치에서 미리보기: `LEDPreviewState`(순수 전이)+`LEDPolicy.target(preview:)` 우선 적용+`LEDSynchronizer.startPreview/cancelPreview`. 3초 뒤 목표 상태로 복귀, Save 없음. `Coordinator`에 previewAvailability/startLEDPreview/cancelLEDPreview. 일괄 패널에도 버튼 연결
- 테스트: MenuTreeTests, TrialRunTests, LEDPreviewTests 추가(전체 통과)

### 정한 것(설계에 없어 판단한 항목)
- ① 목록: 구분선 제외, 메뉴 막대 항목·하위 메뉴가 있는 항목은 고를 수 없음(펼치기만). 고를 수 있는 것은 하위 메뉴 없는 항목. 같은 단계의 같은 제목 둘째 이후(resolve가 첫째를 고름)와 제목 앞뒤 공백(동작 편집이 공백을 잘라 정확 일치가 깨짐)은 회색으로 고를 수 없음. 비활성 항목은 "(지금 비활성)" 표시 후 고를 수 있음(선택 상태에 따라 실행 때는 켜질 수 있어서). 보장: 고를 수 있는 모든 경로를 MenuPathResolver가 찾음(비활성은 마지막 단계에서 .disabled) — 순수 테스트 `everySelectablePathResolvesToItsItem`
- ① 뒤에 있는 앱: 설정 창이 앞이라 대상 앱은 항상 뒤에 있는 채로 읽게 됨(P1b: Lightroom 파일 메뉴 4개). 그래서 읽은 시점에 대상 앱이 최전면이었는지 표시하고, 아니면 "지금 보이는 항목만 나옴 … 앞에 두고 읽으세요" 안내. "5초 뒤 읽기"는 이 안내를 실행하는 수단(5초는 근거 없는 개발 중 값 [미확인])
- ② 일시 정지(Q3): 막지 않음. 근거: Q3의 "동작 실행 없음"은 키패드 누름 처리, 실행해 보기는 설정 창의 버튼이고 Q4·Q5가 동작 확인 수단으로 지정함. ③은 반대로 일시 정지 중 비활성(Q3 "LED 전부 끔"이 명시, 켜면 규칙과 충돌) — 두 쪽이 다르므로 사용자 확인 필요
- ② 실행 뒤 설정 창으로 돌아오지 않음: 활성화 코드를 ② 한 곳에만 두고, 동작 결과를 대상 앱에서 볼 수 있게. 결과는 설정 창에 남음(키를 바꾸거나 창을 닫으면 지움). 키 누름 표시(D13)는 띄우지 않음
- ② 상수: activationTimeout 2초, pollInterval 50ms, settleDelay 150ms는 측정 근거 없음 [미확인]. Finder에서 활성화는 약 0.2초 안에 끝남(로그). Logic·Lightroom 실측 필요
- ③ 상수: 미리보기 3초(설계 "몇 초"), 근거 없음 [미확인]
- ③ 일괄 패널: 6.2가 ledPreview를 한 키로 정의해서 선택한 키 중 가장 작은 번호 하나에만 켜고, 그 키 번호를 화면에 알림
- ③ 겹침: 새 미리보기가 오면 앞 타이머를 취소하고(번호로 구분), 같은 쓰기 차례에서 앞 키는 목표로 되돌리고 새 키를 켬(키 번호 오름차순으로 씀, "앞 키 먼저"는 보장하지 않음). 미리보기 중 앱 실행·종료 알림은 미리보기 키를 덮어쓰지 않고, 끝나면 그 시점의 목표로 되돌림. 장치 해제·일시 정지·종료·장치 전환에서는 미리보기를 버림(종료·전환의 24키 끄기가 미리보기 색도 끔). 설정 창 닫힘에서 바로 되돌림(최소화는 유지, 3초 뒤 자동 복귀)
- effect는 `LEDEffect?`(지금 steady만)로 자리만. 효과 필드 쓰기 없음

### 설계와 달라진 점
- 일괄 패널 미리보기가 키 하나만 켬(6.2 단일 키 정의를 따른 결과). 여러 키를 켜려면 6.2를 배열로 바꿔야 함
- 그 외 없음

### D2 검사
`grep -rnE 'activate\(|openApplication|NSWorkspace.shared.open|AXRaise|kAXFrontmost|yieldActivation' Clasp` 결과:
- Clasp 자신의 창: ClaspApp.swift:54, SettingsModel.swift:168(종료 확인), MenuBarContent.swift:97 `NSApp.activate()`
- 대상 앱 활성화: TrialRunner.swift:29-30(yieldActivation + activate) 한 곳뿐
- AccessibilityPermission.swift:46 `NSWorkspace.shared.open(url)`은 시스템 설정 URL(대상 앱 아님)

### 사용자 확인 필요 항목
1. 설정 창에서 Logic Pro·Lightroom을 실행한 상태로 동작이 있는 키 선택 → "실행해 보기": 대상 앱이 앞으로 나오고 동작이 실행되는지, Logic ⌘B처럼 포커스 의존 동작이 활성화 직후에도 먹는지(150ms 여유가 모자라면 알려 주기)
2. 메뉴 동작 키에서 "앱 메뉴에서 고르기": Lightroom을 뒤에 둔 채 읽으면 파일 메뉴가 4개만 보이는지, "5초 뒤 읽기"를 누르고 Lightroom을 앞에 두면 26개가 나오는지, 고른 경로로 실행해 보기가 되는지
3. "장치에서 미리보기": 3초 켜졌다가 원래대로 돌아가는지, 대상 앱이 실행 중인 키에서 미리보기 중 앱을 종료해도 3초 뒤 목표로 정리되는지, 설정 창을 닫으면 바로 꺼지는지
4. 일시 정지 중 실행해 보기는 되고 미리보기는 안 되는 구분이 맞는지
5. 5초·2초·150ms·3초 상수가 쓸 만한지

### 다음 단계로 넘길 것
- P7f·P7g: `LEDPreview.effect`와 `LEDPolicy.target`(색만 다룸)·`LEDBinding`에 효과 필드를 넣을 때 미리보기가 효과를 쓰도록 연결. 효과 쓰기가 들어오면 `LEDSynchronizer`의 changedKeys 비교(색만 비교)를 색+효과로 확장해야 함
- 설정 창 최소화(windowHidden)에서는 미리보기를 취소하지 않음(3초 뒤 자동 복귀)
- 실행 확인에서 본 기존 동작: 설정 창이 key가 아닌 채로 열리면(자동화로 메뉴 클릭 시) windowShown이 호출되지 않아 우측이 "불러오는 중…"으로 남음. 사용자 조작에서는 NSApp.activate()로 key가 되어 문제없음. P7a 쪽 동작이라 고치지 않음

### 실행 확인
- Debug 빌드를 실행하고 System Events로 조작. config.json 백업(/tmp) 후 시험용으로 키 0을 Finder ⌃⌥⇧J로 바꿔 실행, 끝나고 원본 복원, SHA-256 31ad8573…809e 작업 전·후 같음. Clasp는 PID로 종료
- ③ 로그: `미리보기 시작 keyID=0 00E5FF` → 쓰기 1건 → 3초 뒤 `미리보기 끝(시간)` → `0=000000`로 복귀. 연속 클릭(같은 키 색 변경)에서 첫 타이머가 새 미리보기를 끄지 않음(3.1초 뒤 한 번만 복귀). 창 닫힘 → `미리보기 취소(설정 창 닫힘)` → 복귀 쓰기
- ② Finder(뒤에 있음)로 ⌃⌥⇧J: 활성화 요청 → 성공, Finder 최전면, 설정 창에 "실행해 보기: 실행됨". 메뉴 동작도 ① 시트에서 고른 경로 `파일 › 새로운 Finder 윈도우`로 성공(Finder 새 창은 닫음)
- ① Finder 메뉴를 읽어 계층 목록(Apple, Finder, 파일 …) 표시, "지금 보이는 항목만" 안내 표시, 항목을 누르면 경로가 메뉴 경로 칸에 들어가고 시트가 닫힘
- 못 한 것: 실패 결과 표시(순수 테스트만), 제한 시간 초과, 장치 해제·일시 정지 중 미리보기, 여러 키 일괄 패널 미리보기, 격자 클릭 선택(자동화로 안 됨), Logic·Lightroom 실제 앱

### 검증 결과
- 2026-11-28 P7e-review-1: 통과(3e256a5). 차단·주요 없음. 대상 앱 활성화는 TrialRunner 한 곳(D2 예외). 경미 3건: 일시 정지 중 ②는 되고 ③은 안 됨(사용자 확인), 일괄 미리보기는 한 키, "불러오는 중" 잔류(자동화만)

### 사용자 확인 결과
- 2026-11-28 사용자 확인 1~3 정상(사용자 보고)
  - 1. Lightroom Classic에서 "앱 메뉴에서 고르기"로 프리셋을 골라 저장 → 실제 키로 실행됨
  - 2. 저장하지 않은 상태에서 "실행해 보기"가 바뀐 내용으로 실행됨
  - 3. 라벨 키에서 팔레트 색 미리보기 확인(잘 보이는 색 기록은 Chat에서 D10 확정용으로 사용자가 정리)
- 사용자가 알린 점: 설정 창이 ⌘Tab(앱 전환기)에 나타나지 않음. 원인: Clasp는 LSUIElement(Dock 아이콘 없음, N1) 앱이라 앱 전환기에 나오지 않는다(macOS 동작). 바꾸려면 설정 창이 열린 동안만 활성화 정책을 .regular로 바꾸는 등 N1과 관계된 설계 결정이 필요 → 사용자에게 물음
- P7e 사용자 확인 완료
- 2026-11-28 사용자 결정: 설정 창이 열린 동안만 일반 앱(.regular)으로 바꿔 ⌘Tab·Dock에 나오게 하고, 창을 닫으면 메뉴바 앱(.accessory)으로 돌아간다(N1 예외. 설계 문구는 Chat에서 고침) → 수정 진행(P7e-review-2)

### P7e 수정: 설정 창이 열린 동안 ⌘Tab·Dock에 표시
- 한 일: `ActivationPolicyController`(UI/ActivationPolicyController.swift)가 활성화 정책을 바꾸는 유일한 곳. `SettingsModel.windowShown` → .regular, `windowClosed` → 다음 런루프에서 .accessory(창이 닫힌 뒤라 다른 앱 포커스를 빼앗지 않음, 그 사이 창이 다시 보이면 유지). 기존 NSApp.activate 흐름은 그대로. LSUIElement 그대로
- 정한 것: 최소화는 .regular 유지(Dock에서 다시 열 수 있게). Dock 아이콘 클릭(`applicationShouldHandleReopen`)은 최소화된 설정 창을 다시 보이고 앞으로 냄. 앱 메뉴 막대는 .regular인 동안 시스템 기본 메뉴(종료 ⌘Q → 기존 applicationShouldTerminate 흐름)가 나옴. Dock 아이콘 이미지는 손대지 않음
- 확인: 빌드·테스트 통과. 실행 로그 `활성화 정책 regular 설정 성공`(창 열림) → `설정 창 닫힘` → `활성화 정책 accessory 설정 성공`. config.json 해시 작업 전후 같음, PID로 종료. lsappinfo 출력은 이 환경에서 NULL이라 판단 근거로 못 씀
- 못 한 것: ⌘Tab 목록 직접 확인, .regular 상태에서 실행해 보기(②) 실행, Dock 클릭 재열기, 종료 질문 겹침(코드상 종료 흐름은 변경 없음). 사용자 확인 필요
- 2026-11-28 P7e-review-2: 통과(b771bc5). 설정 창이 열린 동안 .regular, 닫으면 .accessory. 사용자 재확인 필요. 태그 P7e-pass를 이 커밋 뒤로 옮김
- 2026-11-28 사용자 재확인(⌘Tab 표시): 1~3 정상(설정 창이 열린 동안 ⌘Tab에 나옴, 닫으면 Dock·⌘Tab에서 빠짐, 설정 창을 연 채 실행해 보기 정상). 4(최소화 후 Dock으로 다시 열기)는 설정 창에 최소화가 없어 확인 불가 — 사용자 결정으로 수정하지 않음. P7e 사용자 확인 완료

## P7f LED 효과 장치 확인 (관문)

### 시작 커밋
47eef64

### [먼저] 확인
- docs/clasp-design.md 버전 **0.23** 확인(D14 LED 효과, D15 앱 열기 동작, F17, P7f~P7h 추가). 0.23 미만 아님 → 진행. (작업트리에 사용자의 미커밋 수정 있음.)
- [먼저] CLAUDE.md 수정(D1~D14→D1~D15, D2 줄 교체) + 커밋 지시는 **사용자 결정으로 취소**: "CLAUDE.md는 수정하지마". **CLAUDE.md 미변경.** (오케스트레이터 편집 범위 docs/** + 직접 코딩 금지와의 충돌도 보고했고, 사용자가 비수정을 선택.) CLAUDE.md의 "D1~D14"·기존 D2 문구는 그대로 남음(설계 v0.23/D15/P7h와의 차이는 설계 문서를 따름).
- 이 단계의 작업 방식은 오케스트레이터/implementer/verifier 분리 + 최종 판단 오케스트레이터(CLAUDE.md 작업 방식 + 이번 지시)를 따른다.

### 한 일 (P7f 구현 — implementer)
- **ClaspDevice/KeypadDevice.swift**: `DeviceLEDEffect`(F17: `lightMode` [23]하위4 / `trigger` [24] / `onTime` [25] / `offTime` [26], nil=보존; `.steady` LM0/Trigger0; `.blink` LM8/Trigger0 + `blinkOnTime`/`blinkOffTime`; **끔=steady+000000**), `LEDState`(색+효과; `.off`), `KeypadDevice.ledState: [Int: LEDState]`, `setLED(keyID:color:)`→steady + `setLED(keyID:color:effect:)`. **앱 쪽 `LEDEffect`(.steady)와 이름 분리(모듈 한정).**
- **ClaspDevice/SayoDevice6x4F/FrameCodec.swift**: FrameIndex 23/24/25/26(F17) + `ledEffect(of:)` 읽기 + `patchLEDAndEffect`(RGB+효과 한 번 패치, [23] 하위4만·상위4 보존, [24] Trigger, [25][26] nil 보존/값 변경, 대상 외 바이트 불변, 체크섬 F5 재계산, 섹션0x11). 기존 `patchLED` 하위호환.
- **ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift**: `setLED(color,effect)` 보관 프레임→패치→체크섬→쓰기→에코(1회 재시도,6.6) 한 직렬 블록, **Save 없음(D4)**, `ledState`→`LEDState`, 실패 무효화; `setLED(keyID:color:)`→steady; `setAllLEDsOff`(steady+000000); `readLEDFrame`(읽기만).
- **Clasp/Domain/LEDPolicy.swift**: `changedKeys(current: [Int: LEDState])`, **색+효과 비교**(목표=색+`.steady`). 목표/바인딩은 여전히 색+steady(**P7g ledEffect 연결 안 함**), 끔 steady+000000.
- **Clasp/Domain/PressFlashCandidate.swift**(신규, 순수): pressFlash 후보 **8개**(LightMode BlinkOnce9/BreathingOnce3/FadeIn15/Fadeout14 × Trigger PressLightUp1/PressFadeIn3, D14 P7f 순서), 순환.
- **Clasp/Domain/KeypadInputModel.swift** `#if DEBUG`: "**LED 프레임 읽기**"(키/24키, [23]~[29]+63B+효과+체크섬→led 로그), "**LED 효과 시험**"(Key ID·색·LightMode F17·Trigger0~8·on/off 8ms, Save 없음, 다음 동기화 목표 복구 + `requestLEDResync`), "**pressFlash 후보 순서대로 쓰기**"+"**다음 후보**"(현재 번호, 현재 켜짐 색 유지, 색 모르면 쓰기 안 함, Save 없음, 에코); `Coordinator.requestLEDResync`.
- **Clasp/UI/DeviceDiagnosticsMenu.swift** `#if DEBUG`: 위 메뉴 연결 + F17 표 값 Picker.
- **테스트(신규 16)**: CapturedFrameTests F17(+10, 실측 프레임+대상 바이트 변형만; **F17 값표 오픈소스 유래로 프레임 지어내지 않음**), LEDPolicy 효과비교(+1), PressFlashCandidate(+4 +파일), LEDPolicy/LEDPreview 타입 적응. 기존 의도 유지.
- **범위**: P7g(ledEffect 설정/UI/일괄/미리보기, `pressFlash` 구현·채택)·P7h(D15 `activateApp`/`AppActivator`)·D12 미구현. `config.json`/`schemaVersion` 변화 없음. 비공개 API 변경 없음. **CLAUDE.md 미수정.** **커밋·태그 없음.**

### 설계와 달라진 점
- **켜짐·꺼짐 시간 상수(D14 "P7f에서 장치를 보고 정함"; 이 단계에서 기록)**: `DeviceLEDEffect.blinkOnTime = 100`, `blinkOffTime = 100`. **8ms 단위 → 800ms/800ms.** 근거: 실측 `[24][25][26]=01 64 64`, `0x64=100`(사전 확인 3-1 Key ID 20, F17 `[조사]`). **[23] 속도 상위 2비트는 읽은 값 그대로**(F17). `.blink`는 P7f 진단으로만 쓰고 `LEDPolicy`(앱)엔 아직 연결 안 함(P7g). **실제 깜박임 속도·보기 좋은 값은 사용자 확인(3) 후 조정 [미확인].**
- `DeviceLEDEffect.steady`의 `[25][26]`은 nil(**물리 보존**)이되 `LEDState` 비교는 `.steady`; **steady=LM0/Trigger0, 끔=steady+000000**과 정합(F17/D5/6.3). 
- (설계 문자 vs 실측) 실측 Key ID 20 `[23]=00→LightMode0`, `[24]=01→Trigger1`; F17 표상 "Light Mode=1" 아님. 추측으로 채우지 않음. 
- `pressFlash` `.off` 폴백 버그(켜진 색 000000 덮어쓰기)를 P7f 범위 내 안전 수정(ledState→storedLEDColor→readLEDFrame; 확인 불가 시 쓰기 안 함). 
- 경미(verifier): DEBUG-only 주석 vs 멤버 `#if DEBUG` 불일치, `changedKeys` 주석("P7f 아직 효과 연결 없음"→P7g), setLED 무효화 문자차(쓰기 전 실패는 손상 없음). 
- `CLAUDE.md` "D1~D14"·기존 D2 문구는 사용자 결정으로 **미변경**(설계 v0.23/D15/P7h는 설계 문서를 따름).

### 미확인 (P7f)
- **F17 실제 동작 `[미확인]`**: 효과 필드 위치/값표는 설계 `[조사]` + 실측 `[24][25][26]=01 64 64`; **우리 장치에 효과값 써서 확인 안 함.** `[23]` 상위4(속도2·Color Mode) 실제/위치, `[25][26]` 실제 깜박임, 각 Light Mode/Trigger 동작, **pressFlash 8개 중 채택 조합**, **blink 시간**, "누른 뒤 LED 안 꺼짐" 실기기 확인 → 사용자 확인(P7f 관문) + P7g. 
- 진단 메뉴 실제 GUI 동작·OSLog 스트림·실기기 미실행. `[23]~[26]` 웹 도구 비교(1)은 사용자.

### 검증 결과
- 2026-11-28 P7f-review-1: **통과**(오케스트레이터 최종 판단; verifier 참고 통과). Debug·Release 빌드 Swift 6 경고·오류 0, **전체 225 테스트 통과**(209+16), 회귀 없음. 비공개 API `EventSuppressor` 밖 없음, 리소스 해제 유지, 범위 밖 변경 없음(P7f), 설계와 다른 점 위 기록. 경미 5. docs/reviews/P7f-review-1.md.
- 명령: `xcodebuild ... build|test` Debug/Release + xcode-tools BuildProject/RunAllTests. `xcodebuild` 인프라 경고(DVTAssertions)는 Swift 경고 아님.

### 관문
- **docs/gates/P7f-result.md 양식 작성.** 정지. 사용자 확인(1~6) 후, **고친 설계 v0.23+를 docs/에 덮어쓴 뒤 P7g**. (P7f-pass 태그·커밋 여부는 사용자 확인.)
# 진행 기록

## P0 프로젝트 골격

### 시작 커밋
3d9b352

### 한 일
- Xcode 프로젝트를 macOS 전용으로 정리: SUPPORTED_PLATFORMS/SDKROOT macosx, iOS·visionOS 설정 제거, MACOSX_DEPLOYMENT_TARGET 27.0, SWIFT_VERSION 6, ENABLE_APP_SANDBOX NO(ENABLE_USER_SELECTED_FILES, REGISTER_APP_GROUPS 제거), INFOPLIST_KEY_LSUIElement YES, CODE_SIGN_STYLE Automatic, CODE_SIGN_IDENTITY "Apple Development". DEVELOPMENT_TEAM(9A24SJT32H)은 그대로 둠.
- SwiftUI App 생명주기 + `MenuBarExtra`(.menu 스타일) + `Settings` 장면. 템플릿 ContentView.swift 삭제.
- 메뉴(한국어): 손쉬운 사용 허용 여부 표시, "손쉬운 사용 권한 요청"(AXIsProcessTrustedWithOptions, prompt), "설정…"(빈 설정 창), "종료".
- OSLog 로거 `Logger.device/input/action/led/ui`(subsystem "Clasp")를 Clasp/Logging.swift 한 곳에 정의. 메뉴 동작(권한 요청, 설정 열기, 종료, 권한 상태 변경)에 ui 로그.
- 폴더(설계 5.1 계층): Clasp/UI, Clasp/Coordinator(.gitkeep), Clasp/Domain(AccessibilityPermission.swift), 장치 계층은 별도 모듈 ClaspDevice.
- 별도 모듈 판단: **프레임워크 타깃 ClaspDevice를 둠**(테스트 타깃 ClaspDeviceTests, Swift Testing). 이유: (1) 앱 타깃은 SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor라 직렬 큐에서 쓰는 장치 계층에 맞지 않는데, 모듈을 분리하면 기본 격리 없음(nonisolated)으로 둘 수 있음. (2) FrameCodec 같은 순수 함수를 UI·앱 생명주기와 무관하게 단위 테스트(앱 호스팅 없음)할 수 있음. (3) 기기 중립 구조(N5)에서 UI 의존을 컴파일 단계에서 막음. 로컬 Swift 패키지 대신 프레임워크를 고른 이유는 새 프로젝트 형식(project.xcproj)과 Xcode 타깃 템플릿(XcodeNewTarget)으로 안전하게 만들 수 있어서. P0에서는 골격(빈 enum ClaspDeviceModule)과 스모크 테스트 1개만 둠. 앱 타깃이 아직 ClaspDevice를 링크하지 않음(기능 코드가 생기는 P2 이후 연결).
- 공유 스킴 Clasp.xcodeproj/xcshareddata/xcschemes/Clasp.xcscheme 작성(테스트 액션에 ClaspDeviceTests 포함).
- 메뉴 열림 감지: `NSMenu.didBeginTrackingNotification`을 `NotificationCenter.notifications(named:)` async 시퀀스로 관찰해 열릴 때마다 AXIsProcessTrusted()를 다시 확인. 근거: MenuBarExtra .menu 스타일에서 onAppear가 열 때마다 호출되는지 문서(DocumentationSearch)로 확인되지 않음. 타이머 폴링 없음(N2). 관찰 Task는 isolated deinit에서 취소.
- 설정 창: `Settings` 장면 + `@Environment(\.openSettings)` 호출 후 `NSApp.activate()`로 앞으로 가져옴(LSUIElement 앱은 활성화하지 않으면 뒤에 뜰 수 있음).
- .gitignore 추가(xcuserdata, DerivedData, build). 최초 커밋에 들어 있던 Clasp.xcodeproj/xcuserdata를 추적에서 제거.
- reference/hidprobe2.swift를 docs/reference/로 이동(내용 변경 없음). CLAUDE.md, .claude/agents/implementer.md, docs/gates/P0-result.md 작성.
- 명령줄 빌드·테스트: CLAUDE.md의 명령 두 개. 둘 다 성공 확인(서명은 Apple Development, 팀 9A24SJT32H로 자동 서명 성공).

### 설계와 달라진 점
- 없음. (5.1의 계층 중 장치 계층을 Clasp/Device 폴더가 아니라 ClaspDevice 모듈로 둔 것은 구조 선택이며 설계 내용과 충돌하지 않음.)
- Logger 정의는 앱 타깃에만 있음. ClaspDevice 모듈이 로그를 남기게 되면(P3 이후) 모듈 안에 같은 category 정의를 추가하거나 공유 방식을 정해야 함.

### 사용자 확인 필요 항목
- 메뉴를 열 때마다 손쉬운 사용 상태 표시가 갱신되는지(시스템 설정에서 권한을 바꾼 뒤 메뉴를 다시 열어 확인). 명령줄 환경에서는 메뉴를 열어 볼 수 없어 실제 갱신은 미검증. SwiftUI가 추적 중인 메뉴 항목을 즉시 갱신하지 않으면 한 번 늦게 반영될 수 있음.
- "설정…" 클릭 시 빈 설정 창이 앞으로 나오는지.
- 서명 팀(9A24SJT32H)을 Xcode에서 확인하고, 다시 빌드해도 손쉬운 사용 권한이 유지되는지(docs/gates/P0-result.md).
- Dock 아이콘 없음, 메뉴바 아이콘 표시, 종료 동작.

### 다음 단계로 넘길 것
- ClaspDevice 모듈에 FrameCodec(P2)을 추가하고 앱 타깃에 링크·임베드.
- Clasp/Coordinator는 .gitkeep만 있음(P6).
- 입력 모니터링 권한(5.4)은 P0에서 다루지 않음.
- 손쉬운 사용 상태 UI는 8.1의 아이콘 상태(경고) 표시로 확장될 수 있음. 현재 메뉴바 아이콘은 SF Symbol "keyboard" 임시값.

### 검증 결과
- 2026-11-24 P0-review-1: 통과. 차단·주요 없음, 경미 2건(docs/reviews/P0-review-1.md)
- 명령줄 clean build·test 성공. Info.plist(LSUIElement, 최소 27.0), 서명(Apple Development, 9A24SJT32H), Sandbox 엔타이틀먼트 없음 확인
- 메뉴를 열 때마다 손쉬운 사용 상태가 갱신되는지는 코드로만 확인함. 실행 확인은 관문 사용자 확인 3에서 한다


## P1 D1 확인: EventSuppressor 프로토타입

### 시작 커밋
801c906

### 한 일
- ClaspDevice 모듈(기본 격리 없음)에 추가
  - `Logging.swift`: Logger.device/input/action/led/ui를 public으로 정의(앱의 Clasp/Logging.swift 삭제, 앱은 `import ClaspDevice`). 진단 값은 `privacy: .public`.
  - `SuppressionPolicy.swift`: `KeypadRegistryIDs`, `SuppressionPolicy.evaluate`(순수 함수), `KeypadIDStore`(Mutex 보호, 장치 포인터 -> 인터페이스·registry ID).
  - `KeypadFinder.swift`: 임시 장치 찾기("P3에서 DeviceCatalog로 바뀐다" 주석). IOHIDManager로 VID 0x8089/PID 0x0008 매칭, A(0x01/0x06)·B(0xFF00/0x01)를 PrimaryUsagePage/PrimaryUsage로 구분, `IOHIDDeviceGetService` -> `IORegistryEntryGetRegistryEntryID`. 연결·해제 콜백으로 갱신. 독점 옵션 없음. Open 결과가 0xe00002c5면 Karabiner Modify events 안내를 device 로그로 남김(코드 있음, 아래 Open 결과 참고).
  - `EventSuppressor.swift`: 활성(.defaultTap) CGEventTap(keyDown/keyUp/flagsChanged). 비공개 심볼 2개는 이 파일 안에서만 dlsym(RTLD_DEFAULT)으로 찾고, 없으면 탭을 만들지 않으며 status `.symbolsMissing`. IOHID 이벤트 복사본(+1)은 `Unmanaged<AnyObject>.release()`로 해제. tapDisabledByTimeout/UserInput은 tapEnable로 다시 켜고 warning 로그. stop()은 탭 비활성화, run loop source 제거, CFMachPort invalidate, refcon release. 알 수 없는 sender(0 또는 IOHID 이벤트 없음)로 통과한 개수를 세어 stop 때 로그(7장).
  - `InputAccess.swift`: IOHIDCheckAccess(ListenEvent)와 CGPreflightListenEventAccess 조회(요청은 하지 않음).
  - 단위 테스트 `SuppressionPolicyTests`(Swift Testing): sender 0, IOHID 이벤트 없음, 불일치, A 일치, B 일치, 장치 ID 없음, 한쪽 인터페이스만 있음, store 추가·제거. 값은 기호적 정수.
- 앱: `Clasp/Domain/KeypadInputModel.swift`(@MainActor @Observable)가 finder와 suppressor를 소유. 메뉴에 키패드 찾음 여부, A/B registry ID(16진), 차단 상태 문구(동작 중 / 손쉬운 사용 권한 없음(탭 생성 실패) / 이벤트 탭 생성 실패 / 비공개 심볼 없음 / 꺼짐), "입력 차단" 토글(기본 켬, 저장 안 함), "진단 로그" 토글(기본 끔). 메뉴를 열 때(`NSMenu.didBeginTrackingNotification`) 장치 ID·권한·탭 상태를 다시 읽고, 차단이 켜져 있는데 탭이 없으면 탭 생성을 다시 시도한다(폴링 없음). 종료 알림(`willTerminateNotification`)을 `addObserver(forName:object:queue: .main)` 블록(MainActor.assumeIsolated)으로 동기 처리해 탭과 IOHIDManager를 정리(async 시퀀스는 종료 직전에 실행되지 않아 P1-review-1에서 수정, `quit app` 후 "이벤트 탭 중지"·"KeypadFinder 중지" 로그 확인).
- 진단 로그 한 줄(input, info): `key type keyCode sender A.device A.events B.device B.events matchA matchB(none|device|eventService) action=drop|pass`. 메뉴도 A/B 장치 ID와 이벤트 서비스 ID를 표시.
- docs/gates/P1-result.md 양식 작성.

### 확인한 것 (실행 결과, 키는 누르지 못함)
- 빌드·테스트: CLAUDE.md의 명령 둘 다 성공, Swift 6 경고 없음(AppIntents 메타데이터 추출 건너뜀 메시지만 있음).
- 키패드가 연결된 상태로 앱을 실행: 장치 연결 콜백으로 interface=B registryID=0x100003768, interface=A registryID=0x100003769를 얻음(이번 연결 기준, 재연결하면 바뀔 수 있음).
- **IOHIDManagerOpen 필요 여부: 필요 없음.** Open을 호출하지 않아도 매칭 콜백으로 A·B 모두 열거되고 registry ID를 얻음. P1은 입력 리포트를 읽지 않으므로 앱은 Open을 호출하지 않는다(`KeypadFinder(openManager: false)`). Open을 호출한 실행도 성공(0x00000000, Karabiner 영향 없는 상태)이었고 열거 결과는 같음. P2에서 B의 입력 리포트를 받으려면 Open이 필요할 것이므로 그때 Karabiner Modify events 안내(코드는 있음)가 의미를 가짐. 0xe00002c5 경로 자체는 이번에 재현하지 못함(Karabiner 설정을 바꾸지 않음).
- **탭 위치: cghidEventTap.** 근거: (1) 키보드 이벤트가 HID 시스템에서 CGEvent로 만들어지는 가장 앞 지점이라 원래 IOHIDEvent(sender ID 포함)가 붙어 있을 가능성이 가장 높고, (2) 여기서 버리면 세션 이후의 모든 소비자(앱, 다른 세션 탭)에 안 보임. 확인: root 없이, 손쉬운 사용 권한만으로 `.defaultTap` 생성에 성공(cgSessionEventTap도 성공). 단 sender ID가 실제로 유지되는지는 키를 눌러 봐야 알 수 있어 미확인(관문 항목 1). 0이면 cgSessionEventTap(`EventSuppressor.init(location: .session)`)으로 바꿔 비교한다.
- **권한 실행 결과**(이 Mac, 이미 권한을 준 상태의 실행): 손쉬운 사용 AXIsProcessTrusted=true, IOHIDCheckAccess(ListenEvent)=0(granted), CGPreflightListenEventAccess=true, 탭 생성 성공. 화면은 보지 못해 프롬프트가 떴는지는 모름. 입력 모니터링을 별도로 요청해야 하는지는 이 Mac이 이미 granted 상태라 판단할 수 없음(TCC를 초기화하지 않았다). 그래서 메뉴에 입력 모니터링 요청 항목은 두지 않았고 상태만 로그(input)로 남긴다. 권한 없음(탭 생성 실패) 경로의 메뉴 문구는 코드로만 확인.
- 동시성: IOHIDManager와 탭의 run loop source를 모두 메인 런루프(common modes)에 등록하므로 콜백은 메인 스레드에서 불린다. 그래도 콜백이 만지는 공유 상태(registry ID, 진단 플래그, 카운터, 탭 포트)는 전부 Mutex(Synchronization)로 보호하고 콜백은 `@MainActor` 타입을 건드리지 않는다. 생명주기(start/stop)는 `@MainActor`. 콜백 refcon은 `Unmanaged.passRetained`로 넘기고 stop에서 release(탭 생성 실패 때도 release).

### 설계와 달라진 점
- **sender 대조 대상을 인터페이스 하위의 IOHIDEventService로 변경**(P1 관문 관찰 + 사용자 결정). 설계 D1 문구는 "IOHIDManager로 열거한 장치에서 registry ID"인데, 관문에서 키패드 키 이벤트의 sender=0x100003774(0 아님)가 A 장치 서비스(AppleUserHIDDevice 0x100003769)·B(0x100003768)와 불일치해 전부 통과했다. ioreg 구조: AppleUserHIDDevice(A) -> IOHIDInterface(0x100003773) -> AppleUserHIDEventService(0x100003774, Product "SayoDevice 6x4F", PrimaryUsage 6). 즉 sender는 인터페이스 아래 IOHIDEventService의 ID다(Mac 키보드 sender=0x100001c0c는 다름). 사용자가 A·B 각 장치 서비스 하위의 IOHIDEventService ID를 대조하도록 결정했다. 구현: 장치 매칭 시 `IORegistryEntryCreateIterator(kIOServicePlane, recursively)`로 `IOObjectConformsTo(entry, "IOHIDEventService")`인 항목의 registry ID를 모아 인터페이스별로 저장(여러 개 가능). 버리는 조건은 sender가 0이 아니고 A·B의 이벤트 서비스 ID 또는 장치 ID와 같을 때(장치 ID 일치도 유지, 로그의 matchA/matchB가 none/device/eventService로 구분). 0·nil 통과, ID 없음이면 전부 통과는 그대로.
- 핫플러그 타이밍: 장치 매칭 콜백 때 이벤트 서비스가 아직 없을 수 있어, `IOServiceAddMatchingNotification(kIOFirstMatchNotification, IOHIDEventService)`을 메인 런루프에 등록하고 새 서비스가 나타날 때마다 저장된 장치들의 이벤트 서비스 ID를 다시 계산한다(폴링 없음). 알림 포트·이터레이터는 stop에서 해제. 확인: 이미 연결된 상태에서 시작한 실행에서 A 이벤트 서비스 0x100003774(ioreg와 일치), B 0x100003776(ioreg에 존재)이 연결 로그에 나옴. 핫플러그 경로는 실행으로 확인하지 못함(코드만).
- 앱 타깃이 ClaspDevice를 **정적 링크**한다(framework 타깃에 MACH_O_TYPE=staticlib). 이유: 새 프로젝트 형식(project.xcproj)에서 "Embed Frameworks" 복사 단계를 만드는 방법을 알아내지 못했다(build-phases에 `{ "kind": "copy", ... }`는 파싱되지만 destination 키 이름을 몰라 복사가 일어나지 않음, 문서 없음). 동적 프레임워크로 링크만 하면 실행 시 로드 실패라 정적 프레임워크로 바꿨다. P0 판단(별도 모듈, 기본 격리 없음, 테스트 용이성)은 그대로 유지된다. 동적 임베드를 원하면 Xcode UI에서 Clasp 타깃 > General > Frameworks에 "Embed & Sign"을 지정하고 MACH_O_TYPE을 되돌리면 된다. 사용자 확인 필요.
- 설계 7장 "HID 열기 실패 0xe00002c5 안내"는 P1에서 Open을 호출하지 않아 앱에서는 실행되지 않는다(코드는 KeypadFinder에 있음).

### 사용자 확인 필요 항목
- docs/gates/P1-result.md의 5개 항목(키패드 sender ID 0 여부, A/B 일치, Mac 키보드 sender ID, 새어 나온 키, 권한 흐름).
- 정적 링크로 바꾼 것에 대한 판단(위).
- 메뉴를 열 때 장치 ID·차단 상태가 갱신되는지, "손쉬운 사용" 권한을 빼고 켠 상태의 문구.
- 진단 로그는 입력 차단이 켜져 있을 때만 남는다(꺼지면 탭이 없음. 진단 전용 listenOnly 탭은 만들지 않았다).

### 다음 단계로 넘길 것
- 관문에서 sender ID가 0이거나 A·B와 일치하지 않으면 탭 위치를 session으로 바꿔 비교, 그래도 안 되면 D1 폴백(seize + root 헬퍼)으로 전환하고 5장 재설계.
- KeypadFinder는 임시 코드(P3 DeviceCatalog로 교체). 장치 선택(D11)은 아직 없고 VID/PID 고정.
- KeypadInputModel은 Clasp/Domain의 임시 모델(P6 Coordinator에서 대체될 수 있음).
- P2에서 B의 입력 리포트 수신 시 IOHIDManagerOpen이 필요하며 0xe00002c5 안내 경로가 실제로 쓰임.

### 검증 결과
- 2026-11-24 P1-review-1: 수정 필요(주요 1: 종료 알림을 async 시퀀스로 받아 해제 코드가 실행되지 않음). 44f1ad1에서 고침
- 2026-11-24 P1-review-2: 통과. 종료 시 "이벤트 탭 중지", "KeypadFinder 중지" 로그 확인
- 메인 세션 실행 확인: cghidEventTap 생성, A=0x100003769 / B=0x100003768 열거, 빌드·테스트 성공(테스트 9개)
- 키를 실제로 눌러 본 확인(sender ID, 차단, 새는 키)은 관문 docs/gates/P1-result.md에서 한다
- 경미: ClaspDevice 정적 링크(MACH_O_TYPE=staticlib)는 그대로 둔다. P1-result.md에 6절(차단 끔·종료 후 입력)을 추가했다
- 2026-11-24 관문 1차 확인: 입력 차단을 켜도 24키가 입력됨. 키패드 sender가 인터페이스 하위 IOHIDEventService ID였음 → 사용자 결정으로 대조 대상 변경(d681250)
- 2026-11-24 P1-review-3: 통과. A eventServices=0x100003774, B=0x100003776가 ioreg와 같음. 태그 P1-pass를 이 커밋으로 옮김
- 2026-11-24 관문 2차 확인: 통과(사용자 확인 1~3 정상). 키패드 sender=0x100003774(A의 IOHIDEventService)로 모두 drop, Mac 키보드 0x100001c0c는 pass. 자세한 내용은 docs/gates/P1-result.md
- 2026-11-24 사용자 확인 4·6 완료: D1은 CGEventTap 방식으로 확정(대조 대상은 IOHIDEventService). P1 관문 종료

## P1b D2 확인: 뒤에 있는 앱으로 동작 보내기

### 시작 커밋
2e4e5e2

### 한 일
- 파일(앱 타깃 Clasp/Domain, UI):
  - `KeystrokePlan.swift`: `KeyModifier`, `KeyCombo`, `KeystrokePlanner.plan`(순수), `KeyCodeTable`(영문자 a-z, 숫자 0-9의 kVK_ANSI_*).
  - `MenuNavigation.swift`: `MenuNavigator` 프로토콜(추상 메뉴 트리), `MenuPathResolver.resolve`, `MenuLookupError`, `MenuDumper`(들여쓰기 줄 목록).
  - `P1bActionExecutor.swift`: "P1b 시험용, P6에서 ActionExecutor로 발전" 주석. `ActionResult`/`ActionFailure`(종류·메시지·위치), `P1bActionExecutor`(execute, dumpMenu), `AXMenuNavigator`(AX 구현).
  - `P1bTestConfig.swift`: `p1b-test.json` Codable 모델과 저장소(없으면 예시 생성).
  - `P1bTestModel.swift`(@MainActor @Observable), `UI/P1bTestMenu.swift`: 메뉴바 "P1b 시험" 하위 메뉴(마지막 결과 줄, 항목별 "즉시 실행"/"3초 뒤 실행", "메뉴 구조 덤프" 앱 목록, "설정 파일을 Finder에서 보기"). `ClaspApp`/`MenuBarContent`에 연결.
  - 테스트 타깃 `ClaspTests`(새로 추가, 앱 호스트) + `KeystrokePlanTests`, `MenuPathResolverTests`. 공유 스킴 Clasp의 Testables에 추가.
- 첫 번째 인스턴스 기준: 종료 중(isTerminated) 제외 후 launchDate가 가장 이른 것, launchDate가 없거나 같으면 배열 순서가 앞인 것. 근거: `runningApplications(withBundleIdentifier:)`의 배열 순서가 문서화돼 있지 않아 "먼저 실행된 인스턴스"를 명시 기준으로 삼았다. 실행 중이 아니면 "실행 중 아님" 실패(앱 실행 안 함).
- 이벤트 소스: `CGEventSource(stateID: .privateState)`. 근거: 실제 키보드의 수정키 상태(hidSystemState)와 섞이지 않고, 보낸 이벤트가 시스템 전역 키 상태를 바꾸지 않는다. 플래그는 이벤트마다 직접 넣는다. 대상 PID로 `postToPid`.
- 수정키 순서: 수정키 다운(⌘ ⌥ ⇧ ⌃ 고정 순서, 입력 순서 무관, 중복 제거; 이벤트마다 누적 플래그) -> 주 키 다운(전체 플래그) -> 주 키 업(전체 플래그) -> 수정키 업(역순, 플래그가 하나씩 줄어듦). 수정키 이벤트는 실제 하드웨어처럼 type을 flagsChanged로 바꿔 보낸다(왼쪽 수정키 키코드 55/58/56/59). flagsChanged로 바꾸는 것이 수신 앱에서 필요한지/해로운지는 [미확인].
- 키 이름 표는 영문자·숫자뿐. kVK_ANSI_*는 자판 위치 기준이라 QWERTY가 아닌 자판 배열에서 같은 글자가 나오는지는 [미확인].
- 메뉴 탐색: AXUIElementCreateApplication(pid) -> kAXMenuBarAttribute -> AXMenuBarItem 제목 일치 -> 자식 중 AXMenu -> 자식 AXMenuItem 제목 일치 -> ... 마지막에 kAXPressAction. 제목은 정확히 일치(공백·"…" 정규화 없음). 오류 형식(`MenuLookupError.message`, 로그·마지막 결과에 그대로 표시):
  - 못 찾음: `N번째 단계 "제목" 없음. 보이는 항목: [a, b, c]` (N은 1부터, 구분선 제외)
  - 비활성(중간·마지막 모두, 누르지 않음): `N번째 단계 "제목" 비활성`
  - AX 오류: `N번째 단계 "제목" AX 오류 <AXError 코드> (속성 <속성명>)`, AXPress 실패는 `AXPress AX 오류 <코드>`
  - 결과 한 줄: `실패 - <종류> (<N번째 단계>): <메시지>`. 종류: 손쉬운 사용 권한 없음 / 실행 중 아님 / 잘못된 동작 설정 / 이벤트 생성 실패 / 메뉴 항목 없음 / 메뉴 항목 비활성 / AX 오류.
- AX 타임아웃: 앱 요소와 거기서 꺼낸 모든 자식 요소에 `AXUIElementSetMessagingTimeout` 2초. 파생 요소에 앱 요소 설정이 상속되는지 확인하지 못해 각각 설정했다.
- 스레드: 메뉴 탐색·덤프는 물론 키 전송도 `@concurrent` 함수 안에서 실행해 메인 스레드를 막지 않는다(AX는 응답 없는 앱에서 타임아웃까지 블록될 수 있고 메뉴 덤프는 수백 번 IPC). AXUIElement는 그 함수 안에서만 만들고 쓰며 Sendable 값(ActionResult)만 돌려준다. UI 갱신은 @MainActor 모델에서.
- 활성화 금지: activate, open, NSWorkspace 실행, AXRaise, kAXFrontmost 설정 코드 없음(grep으로 확인). 예외는 "설정 파일을 Finder에서 보기"의 `activateFileViewerSelecting`(Finder용, 대상 앱 아님).
- 손쉬운 사용 권한 없음(AXIsProcessTrusted false)이면 이벤트·AX 모두 보내지 않고 "손쉬운 사용 권한 없음" 실패. 코드로만 확인(이 Mac은 이미 허용).
- 로그(action): `동작 이름= 종류= bundleId= pid= 결과=`(성공 info, 실패 error, privacy .public), 메뉴 덤프는 `메뉴 <들여쓴 제목> [비활성] [단축키]` 줄.
- 시험 설정 파일 `~/Library/Application Support/Clasp/p1b-test.json`: `{"items":[{"name","bundleId","kind":"keystroke|menu","keyCombo":{"key","modifiers":[...]},"menuPath":[...]}]}`. 수정키 이름은 cmd/option/shift/control(별칭 command, opt, alt, ctrl). 없으면 예시 4개(Logic Pro ⌘B, Logic Pro ⌥⌘E, Lightroom Classic ⌘⇧E, Lightroom Classic 메뉴 `["File","Export with Preset","<프리셋명>"]`) 생성. 메뉴를 열 때마다 다시 읽고, 파싱 오류는 "마지막 결과" 줄과 error 로그에 표시.
- bundleId 확인(mdls와 Info.plist CFBundleIdentifier 둘 다): Logic Pro 13.0 = `com.apple.logic10`, Lightroom Classic 16.0.1 = `com.adobe.LightroomClassicCC7`. 둘 다 /Applications에 설치돼 있고 지시한 값과 같다.
- 메뉴 이름 언어는 [미확인]: 이 Mac의 시스템 언어는 ko-KR이고 Lightroom Classic 번들에 ko.lproj가 있어 메뉴가 한국어일 수 있다(Finder 덤프는 한국어로 나왔다). 예시의 "File", "Export with Preset"이 안 맞으면 못 찾음 오류의 "보이는 항목" 목록으로 실제 이름을 확인한다.
- 테스트 방식 판단: 앱 타깃 호스트 테스트 타깃 `ClaspTests`를 추가했다(ClaspDevice로 옮기지 않음). 근거: 시험 코드는 P6 ActionExecutor의 바탕으로 앱 타깃 Domain에 두기로 했고, 순수 부분(키 조합 -> 이벤트 순서, 메뉴 경로 탐색·덤프를 추상 트리에 대해)은 AX 없이 검증할 수 있다. 테스트 데이터에 장치 바이트 없음(키코드는 시스템 상수, 메뉴는 가짜 트리). 호스트 테스트라 `xcodebuild test`가 Clasp 앱을 띄우며 이때 p1b-test.json도 생성된다. 새 프로젝트 형식에서 테스트 타깃 추가는 ClaspDeviceTests 항목을 본떠 TEST_HOST/BUNDLE_LOADER를 지정했다.
- 빌드·테스트 성공(테스트 26개: 기존 10 + 신규 16, 신규 중 KeystrokePlan 6, MenuPathResolver 10). Swift 6 경고 없음(AppIntents 메타데이터 건너뜀 메시지 제외).
- 실행 확인: 앱을 실행해 p1b-test.json 생성 확인(내용 예시 4개). System Events(osascript)로 메뉴를 눌러 "메뉴 구조 덤프 > Finder"를 실행해 action 로그에 `메뉴 덤프 시작 bundleId=com.apple.finder 줄=298`과 한국어 메뉴 트리(Apple > 최근 사용 항목 ... 하위 메뉴, 구분선 `---`, `[비활성]`)가 남는 것을 확인. "Logic Pro ⌘B > 즉시 실행"을 눌러 Logic Pro 미실행 상태에서 `실패 - 실행 중 아님` 결과와 로그를 확인. 확인 후 앱 종료. 못 한 것: Logic Pro·Lightroom Classic 실행 상태의 키 조합·메뉴 실행(앱을 실행하지 않았다, 관문 항목), 단축키 문자 표기(`[⌘W]` 등) 실제 앱 확인은 로그에서 일부만 확인, 손쉬운 사용 권한 없음 경로, 3초 뒤 실행.

### 설계와 달라진 점
- 없음. 설계 D2·5.3·7장대로 구현. 추가한 것: 앱 타깃 테스트 타깃 `ClaspTests`(위 판단), 수정키를 flagsChanged로 보내는 선택(설계에 규정 없음).

### 사용자 확인 필요 항목
- docs/gates/P1b-result.md: 앱 × 시험 항목 × 앞/뒤 표(동작 실행됨 O/X, 앱이 앞으로 나옴 O/X), 앱별 메뉴 언어, Lightroom Classic File / Export with Preset 실제 이름(메뉴 덤프), 비고.
- 시험 전에 p1b-test.json의 `<프리셋명>`을 실제 프리셋 이름으로 고칠 것. 메뉴가 한국어면 경로도 한국어로.
- 새 ClaspTests 타깃과 스킴 변경 승인.
- 빌드 후 손쉬운 사용 권한이 유지되는지(서명 동일 여부).

### 다음 단계로 넘길 것
- 관문 결과에서 안 되는 동작이 있으면 그 처리 방식을 이 단계에서 다시 정한다(10장 P1b 행). 키 조합이 뒤에 있는 앱에 안 들어가면 menu 동작 우선 등으로 설계 5.3 수정.
- P6 ActionExecutor로 발전시킬 때: keySequence(지연 포함), 설정 파일(config.json)로 통합, 실패 알림(D13/7장), 같은 bundleId 첫 인스턴스 기준 유지, 자판 배열 의존 해결(키 이름 표 확장 포함).
- 메뉴 탐색의 제목 일치는 정확 일치. 다국어·동적 메뉴(Lightroom 프리셋) 대응은 관문 결과를 보고 결정.

### 검증 결과
- 2026-11-24 첫 구현 시도는 서브에이전트 호출이 중간에 끊겼다. 사용자 결정으로 남은 변경을 지우고 처음부터 다시 구현(0463546)
- 2026-11-24 P1b-review-1: 통과. 차단·주요 없음, 경미 3건(ClaspTests 앱 호스트, 메뉴 언어, 수정키 flagsChanged). 빌드·테스트 26개 성공
- 뒤에 있는 앱으로 동작이 실제로 가는지, 앱이 앞으로 나오지 않는지는 관문 docs/gates/P1b-result.md에서 확인한다

## P2 FrameCodec

### 시작 커밋
8b8d172

### 한 일
- `ClaspDevice/SayoDevice6x4F/FrameCodec.swift`: 순수 Swift 코덱. 인덱스 기준(reportID 제외 63바이트 [0]부터)을 파일 상단 주석에 적고, 인덱스는 `FrameIndex`, 상수는 `FrameConstant` 한 곳에 모음. `FrameCodec`: 체크섬 계산·검증(F5), 읽기 요청 생성(F4), `3c` 응답 파싱(길이·[0]·[3]·체크섬 검사), LED [27][28][29] 패치와 체크섬 재계산(섹션 0x11 아니면 오류), 키 매핑 [28] usage 읽기(섹션 0x10 아니면 오류, 쓰기 없음), Save 프레임 상수·Save 응답 판별(F8), 제품명 읽기 요청 상수(F11), 에코 비교, 입력 버퍼 64바이트에서 reportID를 떼는 `stripReportID`.
- `ClaspDeviceTests/FrameCodecTests.swift`: Swift Testing 15개. 각 테스트 위에 출처 주석. hidprobe2의 seal()·읽기 요청·Save 구성을 테스트 안에 그대로 옮겨 비교.
- `stripReportID`는 두기로 판단(입력 콜백 버퍼 규칙이 사전 확인 3-1에 기록돼 있고 순수 함수). reportID를 붙이는 쪽은 P3.
- 빌드·테스트 성공(`xcodebuild ... test`). Swift 6 경고 없음(AppIntents 메타데이터 건너뜀 메시지 제외).

### 기능별 테스트 근거
| 기능 | 상태 | 출처 |
|---|---|---|
| 체크섬 계산(Save 프레임) | 테스트 있음 | 사전 확인 2-4 `12 ca 84 ...`의 ca 84를 규칙이 재현 |
| 체크섬 계산(제품명 요청) | 테스트 있음 | 2-5 `12 26 1e 04 0c 01`의 26 1e를 재현 |
| 체크섬 = hidprobe2 seal() | 테스트 있음 | hidprobe2.swift seal(), 입력은 읽기 요청 48종(섹션 0x10/0x11 x Key ID 0~23)·Save·제품명 요청 |
| 체크섬 검증 함수 | 테스트 있음(기록된 프레임, 한 바이트 변조) | 2-4, hidprobe2 |
| 읽기 요청 | 테스트 있음 | 2-2·2-3, hidprobe2 readKey/readSec와 바이트 일치 |
| Save 프레임 | 테스트 있음 | 2-4, hidprobe2 ledsave |
| 제품명 읽기 요청 | 테스트 있음 | 2-5 (4) |
| 에코 비교 | 테스트 있음(Save 프레임으로 같음/다름) | 2-5 (1), hidprobe2 `inbox.contains(f)` |
| 입력 버퍼 reportID 제거 | 테스트 있음 | 3-1 "첫 바이트 reportID(0x21), 총 64바이트" |
| 응답 파싱(오류 경로: 길이·헤더·[3]) | 테스트 있음 | F4, 설계 7장. 입력은 기록된 요청·Save 프레임 변형 |
| LED 패치 섹션 오류 / 키 usage 섹션 오류 | 테스트 있음 | 2-2·2-3의 섹션 값 |
| 응답 파싱 성공 경로 | 테스트 데이터 없음 | `3c` 응답 63바이트 전체가 문서에 없음(요약 `…`만 있음) |
| LED R,G,B 패치(바뀌는 바이트 [27]~[29]만) | 테스트 데이터 없음 | LED 프레임 63바이트 전체 미기록. [8]~[10], [15]~[23] 등 불명. 기록된 체크섬 `6a e0`·`6b de`는 0 채움 재구성과 맞지 않음(내가 계산한 값은 다름)이라 지어내지 않음 |
| 키 매핑 [28] usage 읽기 성공 경로 | 테스트 데이터 없음 | 키 매핑 응답 63바이트 전체 미기록(Key ID 20 응답은 `…`로 생략, [21][22][24]~[26][37]~ 불명) |
| Save 응답 판별 양성 | 테스트 데이터 없음 | 응답 앞 8바이트만 기록, 뒤 55바이트 미기록. 음성(Save 요청은 응답 아님)만 있음 |
| 제품명 응답 파싱 | 테스트 데이터 없음 | 응답 프레임 미기록. 음성 테스트만 |

### 설계와 달라진 점
- 없음. 설계 3장 F4~F8·F11, 6.6대로 구현.
- 제품명 응답은 문자열의 시작 인덱스·길이 필드 배치가 문서에 없어 위치를 가정하지 않고, 프레임 안 어디든 UTF-16LE 바이트열이 들어 있는지만 보는 `containsProductName`으로 구현(F11 문구 "응답에 UTF-16LE로 ... 들어 있다"와 같은 수준).
- Save 응답 판별은 앞 6바이트 `12 32 12 04 00 0d`만 본다(2-4·2-5 기록. hidprobe2 출력은 8바이트 `... 00 00`).

### 사용자 확인 필요 항목
- 없음(순수 코드). 응답 프레임 전체 바이트가 필요하면 P3에서 장치로 읽은 실제 응답을 덤프해 테스트 데이터로 추가할지 결정 필요(아래).
- [미확인] 제품명 응답 안 문자열 시작 인덱스와 길이 필드, `3c` 응답 중 LED/키 매핑 [7]~[26] 등의 의미, 응답 체크섬이 모든 `3c` 응답에서 맞는지(문서는 204개 프레임 일치로 기록, 코드는 이를 전제로 응답 파싱에서 체크섬 불일치를 오류로 처리).

### 다음 단계로 넘길 것
- P3: reportID 0x21을 붙여 보내는 전송 계층, 직렬 큐, 에코 타임아웃·재시도(6.6). 첫 실제 응답(키 매핑·LED·제품명·Save)을 덤프해 테스트 데이터 없음 항목의 63바이트 프레임을 확보하면 성공 경로 테스트를 추가한다.
- 응답 체크섬 검증이 실제 장치 응답에서 실패하면 `parseConfigResponse`의 검사를 재검토.

### 검증 결과
- 2026-11-25 P2-review-1: 통과. 차단·주요 없음, 경미 2건(LED 패치 범위 단위 테스트 없음, 응답 체크섬 검사는 P3에서 다시 확인)
- 메인 세션 확인: 테스트 41개 통과. 무작위 프레임 10만 개로 seal()과 일치, 패치 대상 밖 바이트 변경 없음. 기록된 체크섬 차이(6a e0 → 6b de) 재현

## P3 HIDTransport, DeviceCatalog, SayoDevice6x4F

### 시작 커밋
0509a09

### P2에서 넘겨받은 것
- LED 패치 범위를 검사하는 단위 테스트 없음 → 실제 응답 63바이트를 받아 문서에 기록한 뒤 테스트 추가
- 응답 체크섬 불일치를 오류로 처리 → 실제 장치 응답에서도 맞는지 확인

### 한 일
- **HIDTransport**(`ClaspDevice/HIDTransport.swift`): `HIDTransport`(IOHIDManager, 모든 HID 장치 매칭, 매니저는 열지 않음, 독점 없음, 연결·해제·IOHIDEventService 등장 콜백)와 `HIDChannel`(선택 인터페이스 B를 `IOHIDDeviceOpen`으로 열어 입력 리포트 reportID 0x21 버퍼 64바이트 → `FrameCodec.stripReportID`, `SetReport(output, 0x21, 0x21 + 63바이트)`). 열기 실패 0xe00002c5는 Karabiner Modify events 안내를 device 로그와 메뉴 상태 문구로 낸다(재현은 못 함).
- **직렬 큐 구조**: `HIDChannel.serial { io in ... }`가 FIFO 비동기 락(메인 액터, 대기자 continuation 큐)으로 한 번에 한 블록만 실행한다. 읽기-수정-쓰기 전체가 한 블록이라 사이에 다른 쓰기가 끼지 않는다. 쓰기·요청은 `Exchange.request`로만 나간다.
- **응답 대응**: 요청마다 `FrameMatch` 조건 하나를 pending으로 두고(전송 전에 둠) 입력 프레임이 조건에 맞으면 그 요청에 돌려준다. 조건은 `ResponseMatch`(순수 함수): 읽기 응답은 [0]=0x12, [3]=0x3c, 섹션 [5], Key ID [6] 일치(체크섬은 대응 단계에서 안 보고 parseConfigResponse가 검증), 쓰기는 에코(보낸 63바이트와 동일), 제품명은 [0]=0x12 + UTF-16LE 제품명 포함. 맞지 않거나 대기자가 없을 때 온 프레임은 `onUnsolicited`로 넘긴다(P4 InputParser가 쓸 자리, 지금은 버림, 로그 없음).
- **타임아웃 300ms**(`HIDChannel.defaultTimeout`). 근거: 사전 확인 캡처의 응답 17~58ms의 약 5배, 이번 앱 실측 1~44ms(요청 28건, 2회 실행, 시간 초과 0). 채널이 응답 시간 최소·최대와 시간 초과 수를 집계해 연결 완료 로그에 남긴다. 값은 P4 이후 실사용에서 조정 가능.
- **DeviceCatalog**(`DeviceCatalog.swift`, 순수 로직은 `DeviceModels.swift`): `HIDInterfaceInfo`, `DeviceIdentity`(D11 match), `PhysicalDevice`, `DeviceGrouping`, `DeviceMatching`. 선택 장치의 키보드 인터페이스(0x01/6) = A, 벤더 인터페이스(0xFF00 이상) = B로 보고 장치 ID와 IOHIDEventService ID를 `KeypadIDStore`(EventSuppressor가 읽음)에 넣는다. 선택 장치가 없거나 해제되면 비운다. 연결·해제·이벤트 서비스 등장 때마다 다시 계산한다.
- **묶음 기준과 실제 값**: 1순위 조상 `IOUSBHostDevice`의 registry ID(IOHIDDevice 서비스에서 `IORegistryEntryGetParentEntry`로 최대 8단계 위), 없으면 VID+PID+LocationID, 그것도 없으면 인터페이스 단독. 근거: USB 장치 하나 아래 `IOUSBHostInterface@0/@1`이 각각 AppleUserHIDDevice를 갖는 구조(ioreg 확인)라 두 인터페이스가 같은 IOUSBHostDevice로 확실히 묶이고, 같은 VID/PID의 장치 두 대도 서로 다른 IOUSBHostDevice라 구분된다. LocationID는 USB가 아닌 연결(Bluetooth 등)에서 쓰는 2순위. 이 Mac의 실제 값(device 로그): 6x4F 묶음 기준 `IOUSBHostDevice 0x100002d5a`, A(0x01/6) 장치 0x100002d64 이벤트 0x100002d70, B(0xFF00/1) 장치 0x100002d65 이벤트 0x100002d72, LocationID 0x20100000(두 인터페이스 같음). Magic Keyboard(Bluetooth)는 IOUSBHostDevice가 없어 `VID 0x4c PID 0x321 LocationID 0x7b1a3de3` 기준으로 4개 인터페이스가 묶였다(기본 필터를 통과해 후보에 보인다).
- **기본 필터와 식별 정보**: 키보드 인터페이스 + usage page 0xFF00 이상 인터페이스를 함께 가진 장치만 후보(`isDefaultCandidate`). 식별 정보는 VID, PID, 제조사, 제품명, 시리얼(미보고면 nil). 대조(D11): 저장된 match에 시리얼이 있으면 VID+PID+시리얼, 없으면 VID+PID+제품명. 일치 장치가 2대 이상이면 먼저 인식된(`sequence`가 작은) 1대를 쓰고 `matchCount>1` 경고(device 로그, 메뉴).
- **시리얼 보고 여부(설계 9장 미확인 항목): 보고한다.** IOHIDDevice SerialNumber 속성이 `0379D03475183D41520000000000`(IOUSBHostDevice의 USB Serial Number와 같은 값). 두 인터페이스 모두 같은 값. 그래서 임시 선택 장치의 match에 시리얼이 들어간다.
- **설정 파일**(`Clasp/Domain/ConfigStore.swift`): 설계 6.1 경로 그대로 `~/Library/Application Support/Clasp/config.json`. `activeDeviceId`, `devices[].id/driver/match`(vendorId, productId, manufacturer, product, serial 또는 null)만 읽고 쓴다. 나중에 추가될 필드(keys, bindings, led, ui, pause 등)는 **지우지 않는다**: 파일 전체를 JSON 트리(`JSONValue`)로 읽어 보관하고 P3가 아는 필드만 바꿔 다시 쓴다(같은 id의 기존 장치 항목은 driver/match만 덮어씀). 파일이 깨져 있으면 덮어쓰지 않고 오류를 메뉴에 표시한다. 선택된 장치가 없으면 VID/PID가 0x8089/0x0008인 장치를 `dev-1`로 저장한다(`pickDefaultDeviceIfNeeded`, "P7c에서 장치 선택 화면으로 대체" 주석). 이번 실행 결과 파일: activeDeviceId `dev-1`, driver `sayodevice-6x4f`, match {vendorId 32905, productId 8, manufacturer SayoDevice, product SayoDevice 6x4F, serial 0379D03475183D41520000000000}, schemaVersion 1. 키는 정렬해 pretty-print.
- **KeypadDevice / SayoDevice6x4F**(`KeypadDevice.swift`, `SayoDevice6x4F/SayoDevice6x4F.swift`): 프로토콜은 keyCount, state, ledState, writeWarning, connect/disconnect/setLED(키 이벤트 스트림은 P4). 드라이버는 연결 시 열기 → 제품명 요청(F11, 선택 장치에만) → 24키 LED 프레임 읽기를 보관해 LED 쓰기의 바탕으로 쓴다. `setLED`: 보관 프레임(없으면 읽기) → `FrameCodec.patchLED` → 쓰기 → 에코 확인, 에코 없으면 1회 재시도, 그래도 없으면 `echoMissing`을 던지고 `writeWarning`을 세워 메뉴에 경고(보관 프레임은 버려 다음에 다시 읽음). Save는 보내지 않는다(D4). ledState는 쓴 값만 담고 연결·해제 시 비운다(P5 수정: 읽은 프레임은 ledFrames에만 보관). 응답 체크섬 불일치는 `invalidResponse` 오류로 처리하고 원본 바이트를 device 로그에 남긴다. 제품명 응답이 없으면 `.noResponse`로 두고 LED 읽기·쓰기는 하지 않는다(경고를 보고 그래도 쓸지 정하는 화면은 P7c).
- **KeypadFinder 삭제**: DeviceCatalog로 대체. `KeypadIDStore`는 add/remove/setEventServices 대신 `set(_:)`(선택 장치 전체 교체)로 단순화(`SuppressionPolicy` 판정 로직은 그대로, store 테스트 한 건 교체). EventSuppressor는 변경 없음.
- **이벤트 서비스 ID(D1, F12)**: 선택 장치 인터페이스 아래 IOHIDEventService ID를 EventSuppressor의 store에 넣는다(장치 서비스 ID가 아님). 이번 실행: A 0x100002d70, B 0x100002d72. 연결 때마다 새로 찾고 해제 때 지운다. 핫플러그 때 이벤트 서비스가 늦게 붙는 경우는 `IOServiceAddMatchingNotification`(IOHIDEventService)으로 다시 계산한다(P1 방식을 HIDTransport로 옮김).
- **잠자기·재연결 판단**: 연결·해제는 매칭·제거 콜백만으로 갱신된다(깨어난 뒤 장치가 다시 매칭되면 같은 경로). 추가로 `NSWorkspace.didWakeNotification`을 받으면 선택 장치의 이벤트 서비스 ID를 한 번 다시 확인하고(`rescanSelected`, 바뀌면 갱신) 로그를 남기는 안전망을 뒀다(폴링 없음). 실제 잠자기·재연결·재시동은 시험하지 못했다(아래 사용자 확인).
- **메뉴바 진단**(`Clasp/UI/DeviceDiagnosticsMenu.swift`, MenuBarContent에서 호출): 선택 장치 요약·연결 상태·응답 확인 결과·경고(같은 식별 정보 2대 이상, 쓰기 실패, 설정 파일 오류, 0xe00002c5 안내), "장치 정보" 하위 메뉴(후보마다 제품명/제조사/VID/PID/시리얼 보고 여부/묶음 기준/인터페이스별 page·usage·장치 ID·이벤트 서비스 ID·LocationID, "device 로그에 남기기" 버튼), "LED 시험"(Key ID 0~23 Picker + 고정 색 5종 Picker + 적용 버튼 + 결과 줄 + "응답 63바이트를 로그에 남기기"), "LED 전부 끄기"(24키 000000 쓰기 24회). 색 입력은 메뉴에서 텍스트를 받기 어려워 고정 목록(빨강·초록·파랑·흰색·끔)으로 했다. 장치 정보는 device 로그에도 연결·변화 때마다 같은 문장으로 남는다. 이 메뉴 동작은 앱을 눌러 보지 못했고(GUI 조작 불가) 코드와 빌드로만 확인했다.
- **응답 캡처**(P2 인계): 개발용 실행 인자 `-ClaspCaptureP3`이 있으면 연결 직후 제품명 응답·Key ID 20의 LED 응답·Key ID 20의 키 매핑 응답(읽기만) 63바이트를 device 로그에 남기고, Key ID 20에 LED 쓰기 1회(`ff0000`), 1.5초 뒤 원래 색(`123456`)으로 복원(Save 없음)하며 송수신 프레임을 모두 남긴다. 메뉴의 "응답 63바이트를 로그에 남기기"는 쓰기 없이 같은 덤프만 한다. 캡처 바이트는 `docs/clasp-preflight-report.md` 3-1 "추가 확인(Clasp P3 앱 캡처, 2026-11-25)"에 그대로 기록했다. 같은 실행을 두 번 해 바이트가 같음을 확인. LED가 실제로 빨강으로 바뀌었다 돌아온 것은 눈으로 보지 못했고 프레임·에코로만 확인했다.
- **체크섬 확인 결과**: 실제 응답의 체크섬이 F5 규칙(`FrameCodec.checksum`)과 모두 일치했다. 앱이 `parseConfigResponse`(체크섬 불일치를 오류로 처리)로 읽은 LED 24키(Key ID 0~23) 전부, 키 매핑 Key ID 20, 제품명 응답(`isChecksumValid`)에서 실패 0건. `parseConfigResponse`는 고치지 않았다.
- **추가한 테스트**(전체 73개 통과): `CapturedFrameTests`(캡처 4프레임: 체크섬 규칙 일치, LED·키 매핑 응답 파싱 성공, 한 바이트 변조 시 체크섬 오류, 패치 결과가 앱이 실제로 보낸 쓰기 프레임과 바이트 동일, `patchLEDChangesOnlyIndex1_2_and_27_28_29`(인덱스 기준 명시), 복원, 키 매핑 [28] usage 읽기, 섹션 오류, 제품명 응답 확인, 에코, `ResponseMatch` 대응 조건), `DeviceModelsTests`(묶기 3, 기본 필터, 식별 정보, match 대조(시리얼 있음/없음), 미연결, 2대 이상은 먼저 인식된 1대 + 경고, 시리얼로 구분, 선택 장치 A/B ID 변환, 다른 장치 ID 미포함, 기호적 값), `ConfigStoreTests`(ClaspTests: 파일 없음, match 저장·null 시리얼, 모르는 필드 보존, 장치 추가, 깨진 파일은 오류), SuppressionPolicyTests의 store 테스트 교체.
- 빌드(clean build)·테스트 성공, Swift 6 경고·오류 없음(AppIntents 메타데이터 건너뜀 메시지만 있음).
- **앱 실행 확인**(device 로그): 장치 묶음·식별 정보·시리얼 보고·이벤트 서비스 ID·응답 확인("응답 확인됨(제품명 SayoDevice 6x4F)")·LED 24/24 읽기·캡처·종료 시 "HIDChannel 닫음", "HIDTransport 중지", "이벤트 탭 중지"를 확인했다. 확인 후 앱을 종료했다.

### 설계와 달라진 점
- **제품명 응답의 [3]이 0x3c가 아니라 0x34**였다. 설계 F11은 "응답에 UTF-16LE로 들어 있다"만 말하므로 위반은 아니지만, 대응 조건을 `[0]=0x12 + 제품명 포함`으로 두고 [3]은 보지 않는다. 제품명 위치 [7]은 한 건의 관찰이라 코드는 위치를 가정하지 않는다.
- 입력 리포트를 위해 IOHIDManager가 아니라 **선택 인터페이스를 `IOHIDDeviceOpen`으로 연다**(매니저는 모든 HID 장치를 매칭하므로 열면 후보 목록의 다른 장치까지 열게 된다. D11 "다른 장치에는 아무것도 보내지 않는다"를 지키려는 선택). 설계 5.1의 "IOHIDManager 래퍼"는 그대로.
- 설계 7장 "HID 열기 실패 0xe00002c5" 경로는 `IOHIDDeviceOpen` 결과에 적용한다.

### 사용자 확인 필요 항목
- 키패드를 뺐다 꽂은 뒤, 그리고 잠자기에서 깨운 뒤: 메뉴의 "선택 장치의 이벤트 서비스"가 다시 찾음이 되고, 이벤트 서비스 ID가 바뀌어도 입력 차단이 유지되는지, "응답 확인됨"으로 돌아오는지(설계 9장 미확인 항목). 방법: 메뉴 "장치 정보", `/usr/bin/log stream --predicate 'subsystem == "Clasp" AND category == "device"' --level info`. 재시동 후도 같다.
- LED 시험: 메뉴 "LED 시험"에서 Key ID와 색을 골라 적용했을 때 해당 키 LED 색이 실제로 바뀌는지, "LED 전부 끄기"가 24키를 끄는지(쓰기 후 USB를 뺐다 꽂으면 원래 색으로 돌아옴, Save 안 함). 나는 Key ID 20의 쓰기·복원을 프레임·에코로만 확인했고 눈으로는 못 봤으며, 전부 끄기는 실행하지 않았다.
- Karabiner-Elements의 이 키패드 Modify events를 켠 상태에서 앱을 실행했을 때 메뉴에 0xe00002c5 안내가 보이는지(이번 실행은 열기 성공, 재현하지 못함).
- Magic Keyboard가 "후보"에 보이는 것: 기본 필터(키보드 + 0xFF00 이상 인터페이스)를 통과한다. 설계 D11 그대로라 두었다.

### 다음 단계로 넘길 것
- P4: `HIDChannel.onUnsolicited`로 B의 reportID 0x21 입력(종류 `10`의 [8] Key ID)을 받아 InputParser를 만든다. 주기 리포트(`00 28 01 06`, `00 07 NN 0b`)도 여기로 온다.
- P6: 앱 종료 시 24키 LED 끄기(6.4), 장치 연결 시 전체 LED 동기화는 아직 없음. `KeypadInputModel`(P1·P3 임시 모델)은 Coordinator로 대체.
- P7c: 임시 선택 장치 저장(`pickDefaultDeviceIfNeeded`)을 장치 선택 화면으로 대체. 응답 확인 실패 시 "그래도 쓸지" 선택, 드라이버 선택 UI.
- 타임아웃 300ms는 실사용에서 시간 초과가 보이면 조정(채널이 최소·최대 응답 시간을 집계해 로그에 남김).
- `KeypadDevice` 프로토콜에 키 이벤트 스트림과 키 배열은 아직 없다.

### 검증 결과
- 정정: preflight-report 3-1 P3 캡처의 Key ID 20 LED 응답이 61바이트로 잘못 적혀 있어(0 두 개 누락) 로그 원본으로 63바이트로 고침. 같은 절의 4개 프레임이 모두 63바이트이고 CapturedFrameTests 데이터와 바이트 단위로 같음을 스크립트로 확인(코드 변경 없음).
- 2026-11-25 P3-review-1: 수정 필요(주요 1: 문서의 LED 응답 기록이 61바이트). 6da9055에서 고침
- 2026-11-25 P3-review-2: 통과. 캡처 프레임 4개가 문서와 테스트에서 같고 체크섬도 맞음. 테스트 73개 통과
- P2 인계 처리: LED 패치 범위 테스트 추가(실제 응답 기반), 실제 응답 체크섬은 모두 F5와 일치
- 남은 사용자 확인: 장치 정보(시리얼 등), LED 시험과 Key ID 배열, 뽑았다 꽂기, 잠자기·재시동 후 차단과 이벤트 서비스 ID

### 사용자 확인 결과
- 1. 장치 정보(2026-11-25, 사용자가 "device 로그에 남기기"로 확인)
  - 선택 장치: SayoDevice 6x4F / 제조사 SayoDevice / VID 0x8089 PID 0x8
  - **시리얼: 보고함** `0379D03475183D41520000000000` → 설계 9장 미확인 항목 "6x4F 시리얼 번호 보고 여부" 확인. D11 같은 장치 판단은 VID + PID + 시리얼로 한다
  - 묶음 기준: IOUSBHostDevice 0x100002d5a
  - 인터페이스: B page=0xff00 usage=1 장치 0x100002d65 이벤트 0x100002d72 / A page=0x1 usage=6 장치 0x100002d64 이벤트 0x100002d70, 위치 모두 0x20100000
  - 응답 확인됨, 요청 25건, 시간 초과 0건, 응답 1~47ms
  - 다른 후보: Lee의 Magic Keyboard(VID 0x4c PID 0x321, 시리얼 보고함, LocationID 0x7b1a3de3 기준으로 묶임, 인터페이스 4개: 0xff00/75, 0x1/6, 0xff00/11, 0xff00/18). 기본 필터를 통과해 후보로 보인다(review-1 경미, P7c에서 다시 봄)
  - 확인 4의 기준값: 지금 이벤트 서비스 ID A=0x100002d70, B=0x100002d72
- 2. LED 시험(2026-11-25, 사용자 확인): 지정한 Key ID의 키가 지정한 색으로 켜짐, "LED 전부 끄기" 동작함. led 로그: 22:17:31 24키 전부 끔 성공, 22:17:47 Key ID 21 = 0000FF 성공, 22:18:06 Key ID 0 = 00FF00 성공. 켜진 위치가 Key ID 배열과 맞는지는 사용자가 "지정된 Key ID의 LED"로 확인함
- 3. 뽑았다 다시 꽂기(2026-11-25, 사용자 확인 + 메인 세션 로그 정리): 메뉴가 "선택한 장치 미연결" 뒤 다시 연결됨으로 바뀌고, 로그에 "응답 확인됨"이 나옴. 다시 꽂으면 LED는 장치에 저장된 색으로 돌아가고(Save 안 함, D4와 같음), LED를 다시 적용하면 정상 동작
  - 로그(2회 다시 꽂음): 해제 때 suppressor ID가 전부 비워짐 → 연결 때 B, A 순서로 인터페이스가 붙고 이벤트 서비스는 "이벤트 서비스 변경"으로 뒤따라 채워짐 → 응답 확인됨 → LED 24/24 읽음, 시간 초과 0
  - 이벤트 서비스 ID는 다시 꽂을 때마다 바뀜: 처음 A=0x100002d70 / B=0x100002d72 → 22:19:04 A=0x100007753 / B=0x100007755 → 22:19:34 A=0x1000077a3 / B=0x1000077a7. 매번 새 값이 suppressor로 전달됨
- 4. 입력 차단 유지(2026-11-25, 사용자 확인): 다시 꽂은 뒤, 잠자기에서 깨운 뒤, Mac을 다시 시작한 뒤 모두 키패드 입력이 차단됨
  - 재시동(22:26) 후 Clasp 시작(22:29:07) 때 suppressor ID: A.device=0x10000181c A.events=0x1000018cd / B.device=0x100001810 B.events=0x1000018c2. 재시동하면 이벤트 서비스 ID도 바뀌고, 새 값이 전달된다
  - 잠자기 후 ID와 "깨어남" 로그는 남아 있지 않다. info 로그는 재시동하면 사라지고, 진단 로그가 꺼져 있어 drop 기록도 없다. 차단 유지는 사용자 확인으로만 기록한다
- 설계 9장 미확인 항목 "6x4F 시리얼 번호 보고 여부", "다시 연결·잠자기·재시동 후 이벤트 서비스 ID 갱신과 차단 유지"가 확인됨. 설계 문서 반영은 사용자가 한다
- P3 사용자 확인 1~4 완료

## P4 InputParser

### 시작 커밋
e6bd17f

### 한 일
- `ClaspDevice/SayoDevice6x4F/InputParser.swift`: 순수 Swift. `InputIndex`(한 곳, FrameIndex와 같은 기준 = reportID 제외 63바이트 [0]부터): header [0]=0x00, marker [4][5][6]=`00 ff 00`, kind [7], keyID [8], 최소 길이 9. 종류 `10`(누름, [8]=Key ID), `11`([8]=Key ID, 누름 끝 신호). `classify`(상태 없는 분류)와 `process`(D3 방어 상태 포함).
- `ClaspDevice/KeyLayout.swift`: Key ID → 행·열(설계 2장 표, 행 1~6 / 열 1~4). 0~23 밖은 nil.
- `KeypadDevice`에 `onKeyEvent: ((KeyEvent) -> Void)?` 추가(P3 "키 이벤트 스트림 아직 없음" 해소). `SayoDevice6x4F`는 연결 때 파서를 새로 만들고 `HIDChannel.onUnsolicited`에 연결, `disconnect()`에서 콜백 해제와 `reset()`.
- 임시 수신부 `Clasp/Coordinator/KeyEventSink.swift`(P6 Coordinator로 대체 주석): input 로그에 Key ID와 행·열을 남김. `KeypadInputModel.reconcileDriver`에서 연결. 빈 `.gitkeep`은 지움.
- 테스트 `ClaspDeviceTests/InputParserTests.swift`: InputParser 10건, KeyLayout 2건(설계 2장 표 24칸 전부). 빌드·테스트 통과, Swift 6 경고 없음.

#### 판단과 규칙
- **`15` 처리**: 기록상 `15`의 [8]은 Key ID가 아니라 usage(`…15 0e`). 직전 `10`의 [10] usage와 대조하면 일반 키는 맞출 수 있으나(24키 전수에서 `10`의 [10] usage와 키보드 장치 usage가 같음), (a) 서로 다른 키에 같은 usage를 배정할 수 있고 (b) 수정키 키의 usage 위치가 [10]이 아니라 [12](`10 00 12 0a 14 21`)이며 (c) 미디어 키는 `15`가 기록에 없음. 기록으로 확정할 수 없어 `15`는 상태에 쓰지 않는다(무시, debug 로그). 설계 5.1은 `11`·`15` 모두를 방어에 쓴다고 했으나 `11`만 쓴다(아래 "설계와 달라진 점").
- **`11`이 오는가**: 기록에서 일반 키(Key ID 20, 21, 7, 24키 전수 `11` 규칙 [2]=Key ID+1), 수정키 키(키 0: `…11 00`), 미디어 키(키 3: `…11 03`) 모두 `11`이 옴. 수정키 키의 뗌 쪽에는 종류 `13`(`… 13 0a 15 21`)도 오지만 [8]이 Key ID가 아니라 무시한다.
- **연속 10 방어 규칙**: 키별로 "`10`을 받았고 `11`을 아직 못 받음" 집합을 둔다. 집합에 없는 키의 `10`이면 이벤트를 내고 넣는다. 이미 있으면(같은 키의 `10`이 `11` 없이 연속) 버린다. 같은 키의 `11`이 오면 뺀다. 다른 키의 `10`·`11`은 서로 영향 없음. 해제·재연결(disconnect, connect)에서 비운다.
- **알려진 위험**: `11`이 한 번 유실되면 그 키는 다음 해제·재연결까지 눌러도 이벤트가 없다(시간 제한은 기록 근거가 없어 두지 않음). 실제 키 입력에서 `11`이 항상 오는지는 사용자 확인 필요.
- **형식 판별**: [0]=0x00이고 [4][5][6]=`00 ff 00`이며 길이 9 이상이어야 키 리포트로 본다. [4][5][6]은 기록된 모든 키 리포트(`10`/`11`/`13`/`15`/`81`)에 공통이라 넣은 보수적 조건이고, 주기 리포트(`00 28 01 06`, `00 07 NN 0b`)가 우연히 [7]=0x10을 갖는 경우를 줄인다(그 리포트의 [4]~ 이후는 기록이 없다). [1][2](체크섬으로 보이나 계산식 미확인)와 [3](길이로 보이나 미확인)은 판단에 쓰지 않는다.
- **무시하는 리포트**: [0]≠0x00(설정 응답·에코·Save 응답은 [0]=0x12, 그리고 HIDChannel pending이 먼저 가져감), 길이 9 미만(기록된 주기 리포트 `00 28 01 06`, `00 07 NN 0b`는 4바이트까지만 기록), [4][5][6]이 `00 ff 00` 아님, 종류 `11`/`15`/`13`/`81` 및 모르는 종류(상태 갱신은 `11`만), Key ID 0~23 밖(warning 로그).
- **onUnsolicited 확인**: `HIDChannel.received`는 pending 조건에 맞으면 요청에 돌려주고 아니면 `onUnsolicited`로 보낸다. 따라서 응답은 먼저 처리되고 대응되지 않은 프레임만 파서로 온다.

### 테스트 데이터 판단
- 기록된 바이트 그대로: `00 4c 23 08 00 ff 00 10 14 14 0e`, `00 37 15 06 00 ff 00 11 14`, `00 3b 0f 06 00 ff 00 15 0e`, `00 50 2c 08 00 ff 00 13 0a 15 21`, `00 a8 70 07 00 ff 00 81 6f 00`, `00 a8 01 07 00 ff 00 81 00`, `00 28 01 06`, 설정 응답 앞부분, Save 응답 `12 32 12 04 00 0d 00 00`.
- 24키 전수 테스트(`10`의 Key ID 위치): 기록의 규칙(`[1]=0x4c, [2]=(Key ID+usage+1)&0xFF`, `11`의 `[1]=0x37, [2]=Key ID+1`)으로 프레임을 만들고, 생성 규칙이 Key ID 20의 기록된 프레임과 같은지도 테스트했다. 규칙은 24키에서 확인된 것이다. 파서는 [1][2]를 읽지 않는다.
- 일부만 기록된 리포트는 63바이트로 채우지 않고 기록된 길이로 넣었다(파서가 [8]까지만 보므로 가능). 63바이트로 채운 테스트는 두 건뿐이며(길이 독립, 주기 리포트 4바이트 + 0 채움) 채운 0은 기록값이 아니고 "파서가 읽지 않는 위치"를 확인하는 용도다. 채운 0이 기록값처럼 보이지 않게 테스트 주석에 적었다.
- 기록이 없어 지어낸 것에 가까운 부분: 수정키 키 0의 `10` 프레임(`…10 00 12 0a 14 21`)은 [1][2]가 기록에 없어 0으로 두었고([3]=0x0a만 기록), 미디어 키 3의 `10`(`…10 03 00`)도 [1][2][3]을 규칙·0으로 채웠다. 파서가 읽지 않는 위치임을 주석에 적었다. Key ID 범위 밖 테스트는 기록 데이터의 [8]만 24, 255로 바꾼 변형이다(주석에 적음). 실제 캡처 없음: 이 항목들은 "기록 일부 + 파서가 읽는 위치만 기록 그대로"이며, 완전한 실제 프레임은 사용자가 키를 눌러야 캡처할 수 있다.

### 설계와 달라진 점
- 설계 5.1/D3는 `11`·`15`를 연속 `10` 방어에 쓴다고 했으나 `15`는 쓰지 않는다. `15`의 [8]이 usage라 어느 키의 뗌인지 기록으로 확정되지 않기 때문(위 판단). `11`만으로 방어한다.
- 설계 5.1에 없는 [4][5][6]=`00 ff 00` 형식 조건을 키 리포트 판별에 추가했다(기록된 모든 키 리포트 공통).
- 사용자 결정(2026-11-25): A. `11`만 뗌 신호로 쓰고 `15`는 쓰지 않는다(구현 유지). B. [4][5][6]=`00 ff 00` 판별 조건 유지. 설계 D3·5.1 문구 수정은 Chat에서 한다. 코드 동작은 바꾸지 않았다.

### 테스트 데이터 없음 (검증 1 수정)
- 기록되지 않은 바이트를 채운 테스트를 지웠다: 24키 전수 생성 프레임, 수정키 키 0의 `10`, 미디어 키 3의 `10`, 63바이트 0 채움 2건, 키 21 독립 테스트(기록 프레임이 `…`로 생략됨).
- "테스트 데이터 없음(사용자 확인 1의 캡처로 채움)": 24키 각각의 `10`/`11` 실제 프레임, 수정키·미디어 키의 `10`, 키 간 독립. 키 누름은 info 로그 `키 리포트 10 …`에 원본 63바이트, `11`과 연속 10 무시도 원본이 info로 남는다(그 밖의 무시는 debug).
- 24키 부분(24키 `10`/`11` 프레임, 키 간 독립)은 P4 후속에서 실제 캡처로 해결됨. 수정키·미디어 키 `10`은 여전히 데이터 없음
- 남은 테스트는 기록 바이트 그대로이거나, 기록 프레임의 [8]만 바꾼 범위 밖 Key ID 변형뿐이다.

### 사용자 확인 필요 항목
- 앱을 실행한 채 키를 눌러 input 로그(`Clasp:input`)에 "키 누름 Key ID N (행 R 열 C)"이 한 번씩만 남는지(일반 키, 수정키 조합 키, 미디어 키 포함), 빠르게 연타·길게 눌렀을 때 누락이나 중복이 없는지. 확인 명령 예: `/usr/bin/log show --last 2m --predicate 'subsystem == "Clasp" AND category == "input"' --info --debug`
- `11`이 모든 누름에서 오는지(오지 않으면 그 키는 다음 해제·재연결까지 이벤트가 막힘).
- 주기 리포트(`00 28 01 06`, `00 07 NN 0b`)가 실제로 오는 시점. 이번 실행에서는 키를 누르지 않고 약 35초 대기했을 때 한 건도 로그에 없었다(debug 로그 포함).

### 다음 단계로 넘길 것
- P6: `KeyEventSink`를 Coordinator로 대체(Key ID → 바인딩 → 동작). `KeypadDevice.onKeyEvent`는 단일 콜백이라 Coordinator가 하나만 설정한다.
- 연속 10 방어의 `11` 유실 위험(위). 실사용에서 막히는 키가 보이면 시간 제한 등을 사용자와 정한다.
- 주기 리포트의 의미·주기, `15`의 키 대응은 여전히 미확인.

### 검증 결과
- 2026-11-25 P4-review-1: 수정 필요(주요: 기록되지 않은 바이트를 채운 테스트). 사용자 결정 A(뗌 신호로 11만 씀), B([4][5][6]=00 ff 00 판별)는 구현대로 유지
- 2026-11-25 P4-review-2: 통과(d59f9df). 테스트 프레임이 모두 문서 기록과 같음. 키 리포트 원본을 input 로그(info)에 남김
- 사용자 확인 1의 로그로 24키 실제 키 리포트를 얻으면 사전 확인 문서에 기록하고 테스트를 보강한다(다음 단계 또는 별도 작업)

### 사용자 확인 결과
- 2026-11-26 사용자 확인 1·2: 사용자 보고 "정상". 사용자가 붙여 준 input 로그(10:07:08~10:07:19)를 메인 세션이 정리했다
  - 24키를 행 1부터 누른 Key ID 순서가 0,1,2,3 / 7,6,5,4 / 8,9,10,11 / 15,14,13,12 / 16,17,18,19 / 23,22,21,20으로 설계 2장 배열과 같고, 로그의 행·열도 표와 같다
  - 키마다 `키 누름`이 한 번, `11`이 한 번 왔다. `연속 10 무시`는 없었다. 길게 누른 키(Key ID 8 약 1.2초, Key ID 16 약 2초)도 이벤트는 한 번이었다
  - 연타는 사용자 보고로만 확인했다(붙여 준 로그에는 없다)
  - 키 설정은 A~X(usage 0x04~0x1b)였다. 48프레임 모두 `10`은 [1]=0x4c, [2]=(Key ID+usage+1)&0xFF, [7]=0x10, [8]=Key ID, [10]=usage이고, `11`은 [1]=0x37, [2]=Key ID+1, [7]=0x11, [8]=Key ID다(사전 확인 3-1 규칙과 같음). [4][5][6]은 모두 `00 ff 00`
- 실제 키 리포트 48프레임: docs/reference/captures/p4-keys.md 로 옮김(2026-11-26)
- 남은 일: 이 캡처를 사전 확인 문서에 기록하고 InputParserTests를 보강하는 것(지운 24키 테스트를 실제 데이터로 되살림)은 implementer에게 맡길 수 있다. 수정키·미디어 키의 `10`은 이번 캡처에 없다(키 설정이 A~X라서)

## P4 후속: 24키 테스트 복원

### 시작 커밋
930aa46

### 한 일
- ClaspDeviceTests/InputParserTests.swift만 수정(제품 코드 변경 없음). docs/reference/captures/p4-keys.md의 48프레임(63바이트)을 `Capture.frames`에 표 그대로 복사하고 출처·캡처 일시 주석을 달았다
- 24키 테스트 복원(`InputParserCaptureTests`, 인덱스는 reportID 제외 [0] 기준, [7]=종류, [8]=Key ID): 48프레임 구성·63바이트, 전 프레임 [4][5][6]=`00 ff 00`, 24개 `10` → `.press(keyID:)`, 24개 `11` → `.pressEnd(keyID:)`, 캡처 순서 처리 시 keyDown 24번(Key ID 순서 0,1,2,3,7,6,5,4,…,23,22,21,20)·duplicatePress 0번, 서로 다른 키(Key 0·1) 독립, 같은 키 `10` 두 번 → duplicatePress 후 `11` 뒤 다시 keyDown, KeyLayout 행 i/4+1·열 i%4+1
- 기존 사전 확인 문서 기반 테스트는 그대로. 수정키·미디어 키 `10`은 여전히 테스트 데이터 없음
- 데이터 일치 확인: 표 48행과 테스트 소스의 (종류, Key ID, 63바이트)를 스크립트로 대조해 모두 같음(48/48)
- 빌드·테스트(xcodebuild build/test): 성공

### 설계와 달라진 점
- 없음

### 사용자 확인 필요
- 없음

### 다음 단계로 넘길 것
- 수정키·미디어 키 `10` 캡처 확보 시 테스트 추가

### 검증 결과
- 2026-11-26 P4-followup-review-1: 통과. 테스트 프레임 48개가 p4-keys.md와 순서·바이트 모두 같음. 새 테스트 8개를 포함한 전체 테스트 성공. 캡처 표 머리에 16진/10진 표시를 붙임

## P5 AppMonitor, LEDPolicy

### 시작 커밋
834bae9

### 한 일
- Clasp/Domain/AppMonitor.swift: 시작 시 runningApplications로 pid→bundleId 표와 runningBundleIds 초기화, didLaunch/didTerminate로 유지, didActivate는 frontmostBundleId에 값만 보관. 같은 bundleId 다중 인스턴스는 pid별로 추적해 하나가 종료돼도 남아 있으면 실행 중 유지. 실행 여부가 바뀐 bundleId만 onRunningChanged로 알림. 스레드: NSWorkspace 알림은 메인 스레드에서 오고, `queue: .main` + MainActor.assumeIsolated로 처리(기존 종료 알림과 같은 방식, 락 없음). stop()/deinit에서 관찰 해제.
- Clasp/Domain/LEDPolicy.swift(순수): target(6.3), changedKeys(ledState에 없는 키는 바뀜, among으로 키 제한), keys(boundTo:). ClaspTests/LEDPolicyTests.swift 11개(동작 미지정 → 끔, 바뀐 키만, 무효화 후 24키 전부, 앱 키만 등).
- Clasp/Domain/TemporaryBindings.swift: Lightroom(com.adobe.LightroomClassicCC7) Key 0~3 동작 있음, Key 4~7 동작 없음(꺼짐), Logic(com.apple.logic10) Key 8~11. 색: Lightroom 앰버 FF9A00, Logic 시안 00E5FF(D10 "잘 보이는 색", 계열이 멀어 구분됨). P6a에서 설정 파일로 대체 주석.
- Clasp/Coordinator/LEDSynchronizer.swift(임시, P6 Coordinator로 대체): 요청을 대기 범위(전체/앱 집합)에 합치고 쓰기 루프 하나만 돈다. pass마다 그 시점의 runningBundleIds로 목표 계산 → driver.ledState와 비교 → 바뀐 키만 setLED(직렬 큐). 쓰는 중 들어온 요청은 다음 pass로 처리되어 오래된 목표가 나중 것을 덮지 않음. 실패한 키는 ledState가 비워져 다음 동기화에서 재시도. 로그(led): 요청 이유, 바뀐 키 수와 키별 색, 결과, 실패.
- KeypadInputModel: 연결(재연결 포함) connect 완료 뒤 전체 동기화, 장치 해제 시 detach(쓰지 않음, 무효화는 disconnect), 메뉴 진단에 대상 앱 실행 여부와 마지막 동기화 결과 한 줄.
- 종료: ClaspApp에 @NSApplicationDelegateAdaptor(ClaspAppDelegate). applicationShouldTerminate에서 장치가 ready면 .terminateLater, 쓰기 루프를 멈추고 기다린 뒤 켜져 있는(상태 모르는 포함) 키만 끄고(Save 없음) shutdown → reply(true). 제한 시간 3초(쓰기 1건 17~58ms, 재시도 시 최대 약 0.6초, 24건은 보통 1.5초 안쪽; 장치 무응답이어도 앱이 멈추지 않게). 장치 미연결/미준비면 바로 종료. shutdown은 중복 호출 안전(willTerminate와 겹침).

### 설계와 달라진 점
- 사용자 결정(2026-11-26)으로 설계 문구대로 바꿈: 연결마다 ledState를 비운 채(읽은 프레임은 쓰기 바탕으로만 보관) 24키를 모두 쓰고, 종료 때도 24키 모두에 000000을 쓴다.

### 사용자 확인 필요 항목
- 장치 LED가 실제로 앰버/시안으로 켜지고 앱 종료·Clasp 종료 때 꺼지는지 육안 확인(로그로는 쓰기 성공만 확인).
- 색 앰버 FF9A00·시안 00E5FF는 초안이며 라벨 부착 후 확정.
- 장치 분리·재연결 시 전체 동기화는 이번에 실행해 보지 않음(코드 경로만).

### 다음 단계로 넘길 것
- LEDSynchronizer, TemporaryBindings, KeypadInputModel.current/beginTermination은 P6 Coordinator·P6a 설정 파일로 대체. 일시 정지(Q3)·미리보기(제안 ③)·바인딩 변경 시 갱신은 미구현.
- frontmostBundleId는 값만 보관.

### 검증 결과
- 구현 직후 빌드·테스트 성공(경고 없음). 실행 확인(2026-11-26): 시작 시 "전체 24키 바뀜 성공(수정 후 재확인은 아래)", Logic 실행 → Key 8~11 00E5FF 쓰기, 종료 → 000000, Lightroom 실행 → Key 0~3 FF9A00(4~7 변화 없음), Clasp 종료(osascript quit) 시 "종료: 24키 끔, 쓸 키 4개(수정 전) → 실패 0개 → 탭 중지 → 채널 닫음 → 트랜스포트 중지" 로그가 끝까지 남음. 확인 후 Lightroom·Logic·Clasp 종료함.

- 수정 1회(P5-review-1): 연결 시 ledState 미채움·24키 전체 쓰기, 종료 시 24키 모두 끄기로 변경. captureSequence 복원은 storedLEDColor(ledFrames 기준).
- 수정 후 실행 확인: 연결 시 "바뀐 키 24개 … 성공", 종료 시 "쓸 키 24개 … 실패 0개", Clasp 정상 종료.
- 2026-11-26 P5-review-1: 수정 필요. 사용자 결정으로 설계 문구대로 바꿈(연결 시 ledState를 비우고 24키 전체 쓰기, 종료 시 24키 모두 끄기)
- 2026-11-26 P5-review-2: 통과(df69fb0). 메인 세션 실행 확인: 시작 때 "바뀐 키 24개 성공", 종료 때 "쓸 키 24개, 실패 0개" 후 정상 종료. 빌드·테스트 성공

### 사용자 확인 결과
- 2026-11-26 사용자 확인 1~3 모두 정상(사용자 보고)
  - 1. Lightroom Classic 실행·종료에 따라 Key 0~3 앰버(FF9A00) 켜짐·꺼짐, Key 4~7은 계속 꺼짐(동작 미지정, Q1). Logic Pro 실행·종료에 따라 Key 8~11 시안(00E5FF) 켜짐·꺼짐
  - 2. Clasp 종료 시 24키 LED 모두 꺼짐(D6)
  - 3. 대상 앱 실행 중 키패드를 다시 꽂으면 LED가 다시 맞춰짐(6.4 장치 연결 시 전체 동기화)
- P5 사용자 확인 완료

## P6a BindingStore, ActionExecutor, Coordinator, 일시 정지

### 시작 커밋
e2ae66d

### 사용자 결정 (시작 전, 2026-11-26)
- 동작 JSON 형식(설계 6.1 예시에 menu만 있어 정함)
  - keystroke: `{"type":"keystroke","key":"b","modifiers":["cmd"]}`
  - keySequence: `{"type":"keySequence","steps":[{"key":"a","modifiers":["cmd"]},{"key":"e","modifiers":["option","cmd"],"delayMs":200}]}` — delayMs는 그 단계 앞의 대기, 없으면 기본값(구현이 정하고 기록)
  - menu: 설계 6.1 그대로 `{"type":"menu","path":[...]}`
  - 수정키 이름 cmd / option / shift / control(P1b와 같음)

### 한 일
- Clasp/Domain/BindingStore.swift (P3 ConfigStore·P5 TemporaryBindings 대체, 둘과 ConfigStoreTests 삭제)
  - 6.1 스키마 전체 모델: ClaspConfig(schemaVersion, activeDeviceId, led.offColor, ui.pressHud, pause.keepOnRelaunch/paused, devices[]) / DeviceConfig(id, driver, match, keys[], bindings[]) / KeyName(keyId, name) / KeyBinding(keyId, app{bundleId,name}, action?, ledColor). 이름 `Binding`은 SwiftUI와 겹쳐 `KeyBinding`.
  - 기본값: pressHud true, keepOnRelaunch true, paused false, offColor "000000". 섹션이 없는 파일(P3 형식)은 이 기본값으로 읽힌다.
  - 읽기 방식: JSON을 트리(JSONValue)로 읽어 모델로 옮긴다(Codable 합성을 쓰면 항목 하나의 오류가 파일 전체 실패가 되므로). 모르는 동작 type, 빠진 ledColor, 알 수 없는 키·수정키 이름, keyId 중복, 장치 id 중복 등 항목 단위 오류는 그 항목만 `rejected*`에 원본 그대로 보관(저장 때 되살려 사용자 내용을 지우지 않음)하고 LED·동작에서 제외, issues(로그 + 메뉴 "경고:")로 알린다. 모르는 필드(root·장치·키·바인딩 수준)는 extra로 보존.
  - 원자적 저장: 같은 폴더의 임시 파일(`.config.json.tmp-<UUID>`)에 다 쓴 뒤 replaceItemAt로 교체. 실패하면 임시 파일을 지우고 원본 유지.
  - 손상 파일(JSON 파싱 실패·최상위가 객체 아님): `config.json.broken-<yyyyMMdd-HHmmss>`로 이동(백업) 후 기본값으로 시작, issues로 알림. 지원하지 않는 schemaVersion(없음·정수 아님·1이 아님)도 같은 방식(`.unsupported-<날짜>`): 더 새 버전이 쓴 파일일 수 있어 덮어쓰면 내용을 잃고, 이 버전이 해석할 수도 없기 때문. 읽기 자체가 실패하거나 백업을 못 하면 기본값으로 동작하되 저장을 막는다(canSave=false, 원본 보호).
  - 저장 시점(Q4): 장치 임시 선택(pickDefaultDeviceIfNeeded)과 일시 정지 상태 변경뿐.
  - 단위 테스트 BindingStoreTests: 6.1 예시 왕복, 기본값, P3 형식 읽기, 동작 3종+null+생략, 잘못된 바인딩 제외·보존, 알 수 없는 키·수정키, 손상 백업, schemaVersion 2 백업, 임시 파일 경로·잔여물 없음, 쓰기 실패 시 원본 유지.
- Clasp/Domain/ActionSpec.swift: 동작 모델(keystroke / keySequence(steps: KeyStep{combo, delayMs?}) / menu(path)), JSON 읽기·쓰기(사용자 결정 형식), 요약 문자열.
  - 기본 지연: delayMs 없으면 첫 단계 0ms, 이후 단계 200ms (`ActionSpec.defaultStepDelayMs`). 근거: 측정값이 없어 사용자 결정 예시(200)에 맞춘 개발 중 값 [미확인: 실제 앱에서 모자라면 delayMs로 늘린다]. delayMs 범위 0~10000 밖은 오류.
  - 수정키 이름은 cmd/option/shift/control(P1b KeyModifier, 별칭 command/opt/alt/ctrl도 읽음, 저장은 정식 이름·원래 순서 유지). 키 이름은 KeyCodeTable(영문자·숫자)에 있어야 한다. 없으면 로드 시 그 바인딩 제외.
- Clasp/Domain/ActionExecutor.swift (P1bActionExecutor 대체, P1bAction·P1bTestConfig·P1bTestModel·P1bTestMenu 삭제), AXMenuNavigator.swift 분리. keystroke / keySequence / menu. 결과: 성공 / 건너뜀(보내려는 순간 앞에 없음) / 실패(이유). 대상 PID와 `stillFrontmost` 확인 클로저를 인자로 받는다. 활성화 코드 없음. 손쉬운 사용 권한이 없으면 아무것도 보내지 않고 실패(7장).
  - keySequence 중 대상 앱이 최전면에서 벗어나면: 각 단계 앞(지연 뒤)에서 확인하고, 벗어났으면 그 단계부터 남은 단계를 보내지 않고 중단해 `.leftForeground` 실패로 돌려준다(이미 보낸 단계는 되돌릴 수 없고, 다른 앱에 나머지 키가 가는 것이 더 위험). 첫 단계 앞에서 벗어났으면 아무것도 보내지 않은 것이므로 실패가 아니라 "앱이 앞에 없음". keystroke·menu도 보내기 직전에 같은 확인을 한다(Coordinator 판정과 실행 사이 대기열 시간 때문).
- Clasp/Domain/PressDecision.swift (순수): FrontmostApp, PressDecision.decide(binding, runningBundleIds, frontmost), PressOutcome 6종, KeyPressResult(keyID, keyName, appName, actionSummary, ledColor, outcome). ledColor는 요청 목록(키 ID·키 이름·앱 이름·동작 요약·결과)에 더한 값(D13 테두리 색용). PressDecisionTests로 6종과 값 조립, 단계 지연 기본값 검증.
- Clasp/Coordinator/Coordinator.swift (KeyEventSink 삭제, AppMonitor·LEDSynchronizer 소유, 설정·일시 정지 소유). 판정 순서: 일시 정지(로그만) → 설정 창 열림(settingsWindowOpen, 지금 항상 false, P7a 연결 자리) → 키 누른 시점의 NSWorkspace.frontmostApplication(bundleId, PID) → PressDecision(바인딩 없음 → 동작 미지정 → 앱 실행 안 됨 → 앱이 앞에 없음 → 실행). 실행은 앞에 있는 인스턴스의 PID로. 실행은 누른 순서대로 하나씩(Task 체인, keySequence 지연 중 다른 키가 섞이지 않게; 대기 중 일시 정지되면 보내지 않음). 결과는 `onPressResult` 콜백으로 내보내고 action 로그에 남긴다.
- Clasp/Coordinator/FailureNotifier.swift: 실행 실패 알림(UserNotifications). 해석: 실패 1건마다 알림 1개(재시도·반복 없음), 같은 키가 연속 실패하면 알림 식별자(`clasp.failure.key<ID>`)가 같아 알림 센터에서 앞의 것을 교체(쌓이지 않음). 권한: 첫 실패 때 요청(시작 때 묻지 않음, `.alert`), 거부·요청 실패면 알림 없이 action 로그에 경고. "앱이 앞에 없음" 등 실패 아닌 결과는 알리지 않는다(7장). P6b 전까지 ui.pressHud와 관계없이 항상 이 경로(코드 주석에 근거, P6b에서 `!pressHud` 조건으로).
- 일시 정지(Q3, 8.1): 메뉴바 "일시 정지 / 다시 시작"(아이콘도 pause.circle로). 일시 정지 중: EventSuppressor 그대로(입력 차단 유지), LED 24키 모두 끔(ledState와 관계없이 강제 24키 쓰기, Save 없음 — P6a-review-1 주요 1), 동작 없음(결과는 로그만, onPressResult 호출 없음). 다시 시작: LEDSynchronizer가 ledState와 관계없이 24키를 강제로 전부 다시 씀(드라이버 변경 없이 pendingForce로 구현). 정지 중 장치 재연결(attach)·앱 실행·종료 알림은 목표가 "24키 끔"이라 LED를 켜지 않는다(앱 알림은 요청 자체를 무시). pause.paused 저장, 재실행 시 keepOnRelaunch가 true면 이어서 정지로 시작(시작 시 LED 끔), false면 동작 상태. 종료 시 24키 끔은 그대로.
- LEDSynchronizer: 바인딩을 외부에서 받음(updateBindings), paused 지원. 쓰는 도중 정지·해제되면 그 pass를 멈추고 다음 pass가 처리.
- KeypadInputModel: 설정·LED·키 처리를 Coordinator에 위임(ConfigFile/ConfigStore/ledSync/appMonitor/keyEventSink 제거). 메뉴 "경고:" 줄은 coordinator.configIssues.
- P1b 시험 메뉴: **개발 빌드(#if DEBUG)에서만 보이는 "개발 (DEBUG)" 메뉴로 줄이고 "메뉴 구조 덤프"만 남겼다**(Clasp/UI/DevMenu.swift). 시험 항목 실행·p1b-test.json 코드는 제거(정식 경로는 config.json + Coordinator). 덤프를 남긴 근거: 사용자 확인 1에서 menu 동작에 적을 실제 메뉴 이름(한국어)을 확인하는 데 쓸모가 있다. 제안 ①(P7b)이 생기면 제거. CLAUDE.md 명령(`xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' build`)의 기본 구성은 Debug(`-showBuildSettings`: CONFIGURATION=Debug, Build/Products/Debug)라 그렇게 빌드한 앱에도 이 메뉴가 보인다(2026-11-26 확인). 사용자가 이미 아는 이름(`파일 › 사전 설정으로 내보내기 › for_Instagram`, P1b 게이트 기록)만 쓸 거면 필요 없다. ~/Library/Application Support/Clasp/p1b-test.json은 남아 있지만 더 이상 읽지 않는다.
- EventSuppressor 읽기 결과(코드 변경 없음, ClaspDevice/EventSuppressor.swift TapContext.handle):
  - tapDisabledByTimeout/ByUserInput: 콜백에서 context에 보관한 같은 CFMachPort로 CGEvent.tapEnable(enable: true)를 부르고(Mutex로 읽음), 경고 로그를 남긴다. 맞다.
  - 포트는 start()에서 tapEnable 직후 setPort로 넣고 stop()에서 nil로 비운다. 콜백은 메인 런루프에서만 불리므로(start/stop도 메인) 설치 도중 끼어들 수 없다. 포트가 nil이면(= stop 이후, 이때는 소스가 제거·포트가 invalidate되어 콜백이 오지 않음) tapEnable을 건너뛰지만 로그 문구는 "다시 켬"으로 남는다: 실제로는 닿지 않는 경로이고 경미(문구만 부정확).
  - 비활성 이벤트는 `Unmanaged.passUnretained(event)`로 돌려준다(통과). 비활성 알림 이벤트의 반환값은 무시되므로 문제 없다. 그 외 모르는 type도 통과.
  - 재활성화 뒤 비활성 시간 동안 놓친 키 이벤트는 차단되지 않는다(타임아웃 방지 대책은 콜백이 가벼운 것뿐: Mutex 조회와 dlsym 포인터 호출, 로그). 문제로 보이는 것은 없음.

### 설계와 달라진 점
- 이름: `Binding` → `KeyBinding`(SwiftUI 충돌). 설계 6.1 필드 이름은 JSON에서 그대로.
- `led.offColor`는 모델·저장에만 있고 LED 쓰기에는 아직 쓰지 않는다(소등은 D5대로 000000 고정). 설정 화면(P7)에서 값을 바꿀 수 있게 되면 연결.
- 일시 정지 해제 시 "ledState 무효화"는 드라이버를 건드리지 않고 동기화 쪽의 24키 강제 쓰기로 구현(결과 동일, ClaspDevice 변경 없음).
- 7장 "동작 실행 실패 ... 키 누름 표시, 꺼 두었으면 알림 1회": P6b 전이라 표시가 없어 항상 알림 경로 사용(지시대로).
- 결과 종류에 쓰이지 않는 실행 직전 재확인(건너뜀) 추가: 판정 시점과 실제 전송 사이에 앞 앱이 바뀌면 보내지 않는다(D2).

### 사용자 확인 필요 항목
1. config.json에 바인딩을 직접 적어 동작 확인. 앱을 끈 뒤 `~/Library/Application Support/Clasp/config.json`의 `devices[0]`에 `keys`와 `bindings`를 넣는다(현재 파일은 시작 전과 같은 원본이고 바인딩이 없어 LED가 모두 꺼진다). 예(Key 0~3은 사전조사·P1b 기록의 동작. Key ID, 색은 임의):
```json
"keys": [
  { "keyId": 0, "name": "Logic 바운스" },
  { "keyId": 1, "name": "Lightroom Instagram" }
],
"bindings": [
  {
    "keyId": 0,
    "app": { "bundleId": "com.apple.logic10", "name": "Logic Pro" },
    "action": { "type": "keystroke", "key": "b", "modifiers": ["cmd"] },
    "ledColor": "00E5FF"
  },
  {
    "keyId": 1,
    "app": { "bundleId": "com.adobe.LightroomClassicCC7", "name": "Lightroom Classic" },
    "action": { "type": "menu", "path": ["파일", "사전 설정으로 내보내기", "for_Instagram"] },
    "ledColor": "FF9A00"
  },
  {
    "keyId": 2,
    "app": { "bundleId": "com.apple.logic10", "name": "Logic Pro" },
    "action": { "type": "keySequence", "steps": [
      { "key": "a", "modifiers": ["cmd"] },
      { "key": "e", "modifiers": ["option", "cmd"], "delayMs": 200 }
    ] },
    "ledColor": "00E5FF"
  },
  {
    "keyId": 3,
    "app": { "bundleId": "com.adobe.LightroomClassicCC7", "name": "Lightroom Classic" },
    "action": null,
    "ledColor": "FF9A00"
  }
]
```
   (Logic ⌘B는 P1b 사전조사 동작, ⌥⌘E는 사전조사의 단계 예. ⌘A는 Logic 안 포커스 위치에 따라 달라질 수 있어 개발 중 실제로 확인 필요(D2). Lightroom 메뉴 이름은 P1b 게이트 기록(한국어)대로. 키 3은 동작 미지정이라 LED가 꺼져 있어야 한다.)
2. 확인할 것: 대상 앱을 앞에 두고 키 → 동작 실행(⌘B 바운스 창 등은 확인 후 취소). 앱이 뒤에 있을 때 키 → 아무 일 없음(로그 "앱이 앞에 없음"). 앱이 꺼져 있을 때 → LED 꺼짐·반응 없음. 메뉴 경로를 일부러 틀리게 적었을 때 → 알림 센터에 "Clasp: … 동작 실패"(첫 실패 때 알림 권한 요청이 뜸). 메뉴바 "일시 정지" → LED 모두 꺼지고 키 눌러도 동작 없음·원래 문자 입력 차단 유지, "다시 시작" → LED 복구. 일시 정지한 채 Clasp 종료·재실행 → 정지 상태로 시작(LED 꺼짐).
3. 이 단계에서 실제 키패드 키를 눌러 동작을 실행해 보지는 않았다(아래 검증 참고). 첫 실행 결과가 설계와 다르면 알려 달라.

### 다음 단계로 넘길 것
- onPressResult(KeyPressResult)에 P6b 키 누름 표시를 연결하고 알림 경로를 `!config.ui.pressHud` 조건으로 좁힌다. 키 누름 표시가 쓸 6×4 위치는 KeyLayout.position(ofKeyID:).
- settingsWindowOpen은 P7a, 바인딩 변경 시 LED 갱신은 ledSync.updateBindings(저장 시, Q4).
- 동작 실행의 최전면 판단은 키 누른 시점 NSWorkspace.frontmostApplication이며 AppMonitor.frontmostBundleId는 여전히 값만 보관.
- DevMenu(DEBUG)는 P7b에서 제거.

### 검증 결과
- 수정 1회(P6a-review-1): 일시 정지도 강제 24키 끄기, 위 Release 기록 정정, ActionResult→PressOutcome 순수 함수 `PressDecision.outcome(for:)`와 테스트 추가.
- (구현 직후) 빌드·테스트(CLAUDE.md 명령) 성공, Swift 6 경고 없음. 단위 테스트 118개 통과(신규 BindingStoreTests, PressDecisionTests).
- 실행 확인(2026-11-26, Debug 빌드, 시작 전 config.json 백업 후): 기존 config.json(P3 형식)을 읽어 "장치 1개, 바인딩 0개", 바인딩이 없으니 연결 때 24키 모두 000000. 메뉴바에서 "일시 정지"(osascript로 클릭) → "일시 정지" 로그, "동기화 전체(일시 정지: 끔)", config.json의 pause.paused=true 저장. Clasp 종료 후 재실행 → "일시 정지 이어서 시작", 시작 LED 24키 끔. 시험용 임시 바인딩(Finder, Key 0 시안)을 넣은 상태에서 "다시 시작" → "동기화 전체(강제 24키): 0=00E5FF", "일시 정지" → "바뀐 키 1개 0=000000"(수정 전 동작, 수정 후는 아래 재확인). 잘못된 동작 type(applescript) 바인딩은 "알 수 없는 동작 종류"로 제외되고 나머지는 정상 로드. 종료 시 24키 끄기 실패 0개로 정상 종료. 실제 키 누름·동작 실행·알림 표시는 확인하지 못함(사람이 키를 눌러야 함).
- 확인 뒤 config.json을 시작 전 백업 그대로 복원(pause.paused 키 없음 = false, 바인딩 없음). Clasp는 종료함.
- 수정 후 재확인(2026-11-26): 빌드·테스트 성공(경고 없음). 실행해 "일시 정지" → "동기화 전체(일시 정지: 끔)(강제 24키): 바뀐 키 24개 … 성공". 다시 시작 후 종료, config.json은 시작 전 백업으로 복원(pause.paused 없음=false), Clasp 종료함.
- 2026-11-26 P6a-review-1: 수정 필요(주요: 일시 정지 때 바뀐 키만 끔 → 6.4대로 24키). 경미: Release 기록 정정, 결과 변환 테스트
- 2026-11-26 P6a-review-2: 통과(afec33d). 결과 6종 모두 단위 테스트 있음. D2 활성화 코드 없음(설정 창 NSApp.activate만). 저장 원자성·손상 처리·Q3·재실행 이어감 확인. EventSuppressor 탭 재활성화는 코드상 맞음

### 사용자 확인 결과
- 2026-11-26 사용자 확인 1~4 모두 정상(사용자 보고). config.json에 Key 0~3 바인딩(Logic ⌘B, Lightroom 파일 › 사전 설정으로 내보내기 › for_Instagram, Logic ⌘A → ⌥⌘E, 동작 미지정)을 넣고 확인
- 메인 세션이 action·ui 로그(최근 3시간)를 정리한 결과: 결과 "실행됨" 2, "앱이 앞에 없음" 2, "앱 실행 안 됨" 1, "바인딩 없음" 3. 일시 정지 1회, 다시 시작 1회, 일시 정지 중 무시된 키 8건
- 일시 정지 상태로 재실행해 이어지는지는 사용자 보고로 기록한다. 해당 시작 로그("일시 정지 이어서 시작")는 이번 조회 범위에 없었다
- P6a 사용자 확인 완료

## P6b PressHUD

### 시작 커밋
fbb6149

### 한 일
- Clasp/UI/PressHUD.swift: `PressHUDPanel`(NSPanel) + `PressHUD`(표시·교체·페이드).
  - 패널: styleMask [.borderless, .nonactivatingPanel], canBecomeKey/canBecomeMain false, ignoresMouseEvents true(클릭 통과), hidesOnDeactivate false, becomesKeyOnlyIfNeeded, isFloatingPanel, 투명 배경·그림자, animationBehavior .none.
  - level `.statusBar`(실행 시 CGWindowList layer 25 확인). 근거: 일반 창·Dock 위, fullScreenAuxiliary와 함께 전체 화면 앱 Space 위. `.screenSaver`는 메뉴·시스템 UI까지 가려 쓰지 않음.
  - collectionBehavior [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle].
  - 띄우기는 `orderFrontRegardless()`만. makeKey·NSApp.activate 호출 없음. 표시 중 새 누름은 대기 없이 내용 교체 + 진행 중 페이드를 끊고 알파 1로 + 타이머 재시작(generation 카운터로 이전 타이머·페이드 완료 처리가 새 표시를 내리지 않게 함).
- Clasp/UI/PressHUDView.swift: 화면 설계 7절 그대로(360×150, 모서리 22, 배경 #1C1C1E α0.86, 6행×4열 격자 셀 12×13 간격 3, 키 이름 26 bold / 앱 13 / 동작 12 / 결과 점+문구). 테두리·누른 칸 색 = 그 키 LED 색(없으면 #636366). 테두리 α는 실행됨 0.9, 나머지 0.35(화면 설계와 같음). 결과 문구·색: 실행됨(#30D158), 앱 실행 안 됨 · 동작 안 함(#8E8E93), 앱이 앞에 없음 · 동작 안 함(#FFD60A), 바인딩 없음(#8E8E93, 앱 "—"), 동작 미지정 · 동작 안 함(#8E8E93), 실행 실패 · 이유(#FF9F0A). 키 이름 없으면 "키 N"(N=Key ID, 화면 설계의 "키 17"과 같은 방식).
- Clasp/UI/PressHUDScreen.swift: `PressHUDScreenPicker`(순수: CG→AppKit 좌표 변환, 화면 선택)와 `FrontWindowLocator`.
  - 창 찾기: CGWindowListCopyWindowInfo(.optionOnScreenOnly, .excludeDesktopElements)는 앞→뒤 순서. 대상 앱 PID(NSRunningApplication.runningApplications(withBundleIdentifier:))가 소유한 layer 0, alpha>0, 한 변 64pt 이상인 첫 창. 읽는 값은 소유 PID·bounds·layer·alpha뿐이라 **화면 기록 권한 불필요**(창 제목·이미지만 권한 대상이라 쓰지 않음). 실행 확인: 권한을 따로 준 적 없는 상태에서 Xcode 창을 찾아 "창=있음" 로그.
  - 화면 선택 규칙: 창이 있으면 겹치는 넓이가 가장 큰 화면(동률이면 앞의 화면) → 창이 없거나 어느 화면과도 겹치지 않으면 마우스가 있는 화면 → 그것도 없으면 NSScreen.screens.first. 패널은 그 화면 frame의 중앙.
  - CG 좌표(위쪽 원점) → AppKit(아래쪽 원점): y = 기본 화면(screens[0]) 높이 − maxY.
- Clasp/UI/PressHUDConfig.swift: 상수 한 곳. 표시 1200ms(음량·밝기 HUD보다 약간 짧게, 연타해도 거슬리지 않고 읽을 만한 길이), 실패 2200ms(이유 문구를 읽도록), 페이드 0.25초. `PressHUDPolicy.shouldShow(pressHudEnabled, paused, settingsWindowOpen)`: 표시 여부 판단은 이 한 곳(순수).
- Coordinator: PressHUD 소유. emit에서 PressHUDPolicy 통과 시 표시. 실행 실패 알림은 `!config.ui.pressHud`일 때만(표시가 켜져 있으면 표시가 대신하므로 중복 없음, P6a 주석대로). 일시 정지로 바꾸면 표시를 즉시 닫는다. 일시 정지 중에는 handleKey가 결과를 내보내지 않으므로(확인) 표시도 없다. settingsWindowOpen은 handleKey에서 이미 걸러지고 정책에도 들어 있다(P7a 연결 자리).
- KeyPressResult에 appBundleId 추가(Q6 창 찾기용). PressDecision.result가 채움.
- 메뉴바 "키 누름 표시" 토글(MenuBarContent) → `Coordinator.setPressHudEnabled`: 바꾸는 즉시 persist(BindingStore 원자적 저장). 저장 실패면 config가 그대로라 토글이 되돌아간다(실패는 configIssues·로그). 끄면 표시 중인 HUD도 닫는다.
- DEBUG 개발 메뉴 "키 누름 표시 미리보기": 결과 6종 + "실행됨(최전면 앱 창 기준 화면)". 근거: 키패드를 누를 수 없는 환경에서 표시·화면 선택·최전면 불변을 눈·로그로 확인. 활성 장치의 실제 바인딩(첫 항목)·키 이름을 쓰고 지어낸 장치 데이터 없음. 바인딩 없음 미리보기는 바인딩에 없는 가장 작은 Key ID. ui.pressHud 설정과 무관하게 띄움. 표시 직후 100/500/1500ms에 NSWorkspace 최전면 앱을 로그.
- 테스트 PressHUDTests(7): 창이 있는 화면, 두 화면에 걸친 창은 넓은 쪽, 창 없음→마우스 화면, 창이 화면 밖→마우스, 모두 없음→nil, CG→AppKit 변환, 표시 정책 4조합. 화면 사각형은 임의의 예시값(장치 데이터 아님).

### 설계와 달라진 점
- 없음. 설계가 정하지 않은 부분의 해석: (1) 동작 미지정의 표시 문구는 화면 설계에 그림이 없어 "동작 미지정 · 동작 안 함"(회색)으로 정함. (2) 알림 조건을 `!pressHud`로만 둠: 표시가 켜져 있는데 설정 창이 열린 사이(Q7)에 끝난 실패는 표시도 알림도 없이 로그만 남는다(키 누름 시점에 이미 걸러져 거의 없는 경로). (3) 저장 시점: 8.6이 "일반 설정은 바꾸는 즉시 반영, Q4 저장 버튼은 키 편집 화면에만"이라고 하므로 Q4와 충돌 없음. 단 P7a에서 키 편집 draft가 있을 때도 이 토글은 draft와 무관하게 config.json의 ui만 바꾼다(persist는 현재 config 위에서 ui만 교체).

### 사용자 확인 필요 항목
- 실제 키패드 키를 눌러 HUD가 뜨고 대상 앱이 최전면으로 남아 동작이 실행되는지(Lightroom Classic·Logic Pro).
- 전체 화면 앱 Space 위에 뜨는지, 다른 Spaces·두 번째 화면에서 대상 앱 창 쪽에 뜨는지(여기서는 단일 Space·한 화면에서 layer 25와 화면 선택 로그만 확인).
- 화면 모양(스크린샷 권한이 없어 눈으로 못 봄: `screencapture` 실패) — 메뉴바 > 개발 (DEBUG) > 키 누름 표시 미리보기에서 6종을 보고 화면 설계와 같은지.
- 표시 시간(1.2초/실패 2.2초)·페이드(0.25초) 값이 적당한지(PressHUDConfig.swift).

### 다음 단계로 넘길 것
- P7a: 설정 창 열림/닫힘 때 `Coordinator.settingsWindowOpen` 설정(HUD는 이미 정책에서 처리). 일반 설정 화면에 키 누름 표시 토글을 같은 `setPressHudEnabled`로 연결(8.6).
- 제안 ②(실행해 보기)가 생기면 DEBUG 미리보기·KeyPressResult 재사용 가능.

### 검증 결과
- 2026-11-26 P6b-review-1: 통과(b4b67a6). 차단·주요 없음, 경미 2건(설정 창 열린 사이 실패 알림 경로는 P7a에서, 모양·전체 화면·다중 화면은 사용자 확인). 빌드·테스트 성공

### 사용자 확인 결과
- 2026-11-26 사용자 확인 1~5 모두 정상(사용자 보고)
  - 1. 다른 앱에서 타이핑 중 키패드 키를 눌러도 타이핑이 끊기지 않음(패널이 포커스를 가져가지 않음)
  - 2. 다중 화면: 대상 앱 창이 있는 화면 가운데, 대상 앱이 꺼져 있으면 마우스가 있는 화면(Q6)
  - 3. 전체 화면 앱 위에서도 표시됨
  - 4. 결과 6종 표시 확인(실행됨, 앱이 앞에 없음, 앱 실행 안 됨, 바인딩 없음, 동작 미지정, 실행 실패)
  - 5. 표시 직후 같은 키를 다시 눌러도 동작 실행됨(대상 앱이 최전면으로 남음, D2)
- 표시 시간 1.2초 / 실행 실패 2.2초 / 페이드 0.25초는 기본값 그대로 둔다(사용자 조정 요청 없음)
- P6b 사용자 확인 완료

## P7a 설정 창: 키 편집 기본

### 시작 커밋
8025a28

### 한 일
- 새 파일: Domain/{LEDColors, KeyEdit, SettingsDraft}.swift, UI/{AppCatalog, SettingsModel, SettingsWindowTracker, KeyGridView, KeyEditorView, ActionEditorView}.swift, UI/SettingsView.swift(교체), ClaspTests/SettingsDraftTests.swift(18개). 수정: Coordinator(settingsWindowOpen 연결·onKeyFound·saveKeyEdits·실패 알림 조건), ClaspApp(SettingsView 인자), KeystrokePlan(KeyCodeTable.name(forKeyCode:) 역조회).
- 화면: 기존 `Settings` 장면 유지(메뉴바 "설정…"이 NSApp.activate로 앞으로 가져옴). 상단(키 배치 · 장치 이름·연결 상태 · 비활성 "장치 관리…/앱 플러그인…/일반…" — P7c/P7e/P7d 자리) / 좌측 6×4 격자(KeyLayout 지그재그 그대로, 행·열 → Key ID 역표) / 우측 키 하나 편집 / 하단(저장하지 않은 변경 있음, 취소, 저장).
- 칸 상태(화면 설계 9절, `CellInfo.make` 순수 함수): 빈 키 = "비어 있음"(이름만 있으면 이름은 표시, 색 막대·LED 표시 없음) / 앱+동작 = 앱·동작 요약, 우상단 "LED 켬/끔"(6.3: 바인딩+동작+앱 실행 중일 때만 켬), 좌하단 설정 색 막대, 앱이 실행 중이면 그 색으로 옅게(α0.18) / 앱+동작 없음 = "동작 미지정", LED 끔(Q1) / 선택 = 파란 테두리 / 키 찾기 = 초록 점선(1.2초) / 앱 미설치(NSWorkspace.urlForApplication == nil, 실행 중이면 설치로 봄) = 주황 "앱 미설치". 칸은 draft 기준이라 편집 중 "저장하면 이렇게 된다"를 보여 준다(LED 실제 쓰기는 저장 전까지 없음).
- 우측 편집: 키 이름(D9) / 대상 앱 / LED 색 / 동작 종류 4개 세그먼트(동작 없음·키 조합·키 순서·메뉴) + 편집 영역 / "바인딩 삭제" / "실행해 보기"(비활성 자리). 앱을 고르기 전에는 LED 색·동작 영역이 비활성(바인딩은 앱을 고르면 생김).
- 대상 앱(8.3): 팝오버에 ① 실행 중인 앱(NSWorkspace.runningApplications 중 activationPolicy .regular, Clasp 자신 제외) ② 설치된 앱 ③ "다른 앱 선택…"(NSOpenPanel .application). 검색 필드. 이름·아이콘 표시, 저장은 `AppRef{bundleId, name}`. 목록은 팝오버를 열 때 한 번 조회(폴링 없음).
  - 설치 앱 조회 방법: **Spotlight NSMetadataQuery**(`kMDItemContentTypeTree == 'com.apple.application-bundle'`, 범위 NSMetadataQueryLocalComputerScope)로 경로를 받고 Bundle로 Info.plist를 읽어 bundleId·이름을 얻는다(메인 밖에서). 근거: DocumentationSearch로 LaunchServices·NSWorkspace 문서를 찾았으나 "설치 앱 전체"를 돌려주는 공개 API를 찾지 못했고(문서 검색 결과 무관), SDK 헤더 LSInfo.h에도 LSCopyAllApplicationURLs가 없다(LSCopyApplicationURLsForBundleIdentifier는 번들 ID를 알아야 함, NSWorkspace.urlsForApplications(toOpen:)은 콘텐츠 유형별). 폴더를 직접 훑지 않으면서 하위 폴더·~/Applications까지 시스템 색인이 알고 있다. 실행 확인: 색인 501개 → 앱 안의 앱(경로에 ".app/")·LSBackgroundOnly 제외 405개. `mdfind`로 /Applications/Adobe Lightroom Classic/…, ~/Applications 하위가 색인에 있음 확인(목록 화면에서 Lightroom Classic이 나오는지는 사람 눈 확인 필요). 한계: Spotlight가 꺼져 있거나 색인에 없는 앱은 목록에 없다 → 실행 중 목록과 "다른 앱 선택…"으로 보완.
- LED 색: D10 팔레트 7색+4색(값은 표 그대로, `LEDPalette`) 스와치 + HEX 입력(`#` 허용, 6자리 16진 검사 — RGB(hex:)가 "+12345" 같은 부호 입력도 받아서 `HexColor.parse`로 따로 검사). 잘못된 HEX는 입력 칸 옆에 표시하고 저장 버튼을 막는다. "장치에서 미리보기"는 비활성 자리.
  - 기본값(D5): 새 바인딩을 만들 때 같은 앱의 다른 키가 있으면 그 색(같은 앱 = 같은 계열, D10), 없으면 "라벨이 잘 보이는 색" 7색 중 이 장치의 다른 바인딩이 쓰지 않는 첫 색(앱마다 다른 계열이라는 D10 전제), 모두 쓰였으면 첫 색(흰색 FFFFFF). 근거: 설계가 "기본값 하나를 개발 중 정한다"고만 했고, D10의 "앱마다 구분되는 색" 전제를 따르면 고정값 하나보다 낫다. 사용자가 팔레트·HEX로 바꾼다.
- 동작 편집: 키 조합 = "기록" 버튼 → 창 안 로컬 키 모니터(NSEvent.addLocalMonitorForEvents(.keyDown), 전역 아님·입력 모니터링 권한 불필요)가 다음 keyDown 하나를 받아 ⌘⌥⇧⌃ + 키로 기록, 그 키는 창에서 소비. Esc는 기록 취소. 지원 키 = KeyCodeTable의 영문자 a~z·숫자 0~9뿐이고 그 밖(Return·F키·Space·기호 등)은 거부하고 "지원하지 않는 키입니다" 안내. 키 순서 = 단계 추가·삭제·▲▼ 순서 이동(드래그 대신), 단계별 기록, 2단계부터 지연(ms) 입력(빈 칸 = 기본 200, 첫 단계 0; 0~10000 정수 아니면 저장 막음). 메뉴 = 단계별 제목 텍스트 칸(추가·삭제), "앱 메뉴에서 고르기"는 비활성 자리. 종류별 편집값을 따로 들고 있어 종류를 바꿨다 돌아와도 입력이 남는다. 미완성(예: 조합 미기록)이면 저장 시 동작 미지정으로 저장되고 영역 아래 주황 안내가 뜬다.
- draft·저장·취소·닫기(Q4): 창이 보이게 되면 현재 config에서 `SettingsDraft`(활성 장치 keys/bindings 사본 + 기준본) 생성, 편집은 `KeyEdit` → `draft.apply`로만. "저장" → `Coordinator.saveKeyEdits`: 현재 config 위에 **해당 장치의 keys/bindings만** 교체해(`draft.applied(to:)`) BindingStore 원자적 저장 → config 교체 → `ledSync.updateBindings`(전체 동기화) 순. 실패하면 config·LED 그대로. ui·pause·led·다른 장치·rejected*·모르는 필드(extra)는 저장 시점의 현재 값을 그대로 둔다(메뉴바 토글이 draft 이후에 바뀌어도 덮어쓰지 않음, 단위 테스트). "취소" = draft를 기준본으로. 창 닫기(빨간 버튼·⌘W): NSWindow delegate를 감싼 `CloseGuard.windowShouldClose`가 변경이 있으면 시트로 저장/저장 안 함/취소를 묻는다(저장이 실패하거나 입력 오류면 창을 연 채 둠). 창이 닫히면 draft를 버리고 다시 열면 현재 config에서 새로 만든다. 이름을 비우면 keys 항목 삭제, "바인딩 삭제"는 바인딩만 지우고 keys 이름은 남김(D9, 6.1).
- settingsWindowOpen 추적: `SettingsWindowTracker`(NSViewRepresentable)가 NSWindow 알림을 직접 본다. 기준 = `NSWindow.isVisible`. 보이게 됨(didBecomeKey·didDeminiaturize에서 isVisible 확인) → true, 최소화 → false(draft 유지), willClose → false(draft 버림). SwiftUI onAppear/onDisappear는 Settings 창을 닫았다 다시 열 때 일관되지 않아 쓰지 않았다. 다른 창에 가려진 경우(occlusion)는 열림으로 본다(닫은 게 아니고 키 찾기는 계속 유효). 실행으로 로그 "설정 창 열림(키 찾기 켬)/닫힘(키 찾기 끔)"과 다시 열기를 확인.
- 키 찾기(Q5): Coordinator.handleKey가 일시 정지가 아니고 settingsWindowOpen이면 동작·키 누름 표시 없이 `onKeyFound(keyID)` 호출 → SettingsModel이 그 칸을 선택하고 1.2초 초록 점선. 일시 정지 중에도 키 찾기는 한다(사용자 결정: Q3가 막는 것은 동작 실행·표시).
- 권한 배너: AXIsProcessTrusted false면 상단에 "손쉬운 사용 권한이 없어 동작 실행과 원래 키 입력 차단이 되지 않습니다"와 "시스템 설정 열기"(x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility). 다시 확인은 창이 열릴 때(tracker onShown)와 NSApplication.didBecomeActiveNotification에서만(폴링 없음).
- P6b 경미 사항(설정 창이 열린 사이 끝난 실행 실패): 설정 창이 열려 있으면 키는 동작을 시작하지 않으므로 이 경로는 "창을 열기 전에 시작한 keySequence가 창이 열린 뒤 실패로 끝나는" 경우뿐이다. 그때 HUD는 Q7로 안 뜨니 알림이 필요하다고 판단해, 실패 알림 조건을 "HUD가 표시되지 않았고 일시 정지가 아닐 때"로 바꿨다(기존 `!pressHud`와 합침). 이제 표시도 알림도 없이 사라지는 경로는 일시 정지 중에 끝난 실패(Q3: 표시 없음)와 로그뿐이다.

### 설계와 달라진 점
- 없음. 설계가 정하지 않은 부분의 해석: (1) [사용자 결정으로 수정됨, P7a-review-1] 키 하나 편집에도 Q2 적용: 동작이 있는 키의 대상 앱을 다른 bundleId로 바꾸면 확인("대상 앱을 바꾸면 이 키의 동작이 지워집니다")을 띄우고, 확인 → 동작 미지정 + 앱 변경, 취소 → 앱 변경도 취소(draft에만 반영). (2) 칸·편집 영역의 LED·상태는 draft 기준. (3) [사용자 결정으로 수정됨] 키 찾기는 일시 정지 중에도 한다(설정 창이 열려 있으면 handleKey가 일시 정지 검사보다 먼저 onKeyFound를 부름. 동작·표시는 없음). (4) 동작 종류에 "동작 없음"(Q1) 세그먼트 추가(화면 설계 8절은 3개).

### 사용자 확인 필요 항목
- 앱을 실행해 설정 창 모양이 화면 설계(3·5·8·9절)와 같은지(스크린샷을 못 찍어 눈으로 못 봄; UI 요소 목록으로 구성만 확인).
- 실제 키패드 키를 눌러 설정 창에서 해당 칸이 선택되고(초록 점선) 동작이 실행되지 않으며 키 누름 표시가 안 뜨는지.
- 대상 앱 목록에 Lightroom Classic(/Applications/Adobe Lightroom Classic/)이 설치 앱으로 나오는지, "다른 앱 선택…"이 되는지.
- 키 조합 기록(⌘B 등 기록, 지원하지 않는 키 안내), 키 순서 단계 추가·삭제·순서·지연, 메뉴 경로 입력 → 저장 → 실제 키로 동작하는지.
- 손쉬운 사용 권한을 끈 상태의 배너(이 Mac은 허용 상태라 확인 못 함). 앱 활성화 때 배너가 사라지는지.
- 변경 후 창 닫기 시 저장/저장 안 함/취소 질문(⌘W 포함).

### 다음 단계로 넘길 것
- P7b: 여러 키 선택·일괄 지정(D8), Q2 확인, DevMenu(DEBUG) 제거. SettingsModel.selectedKey를 집합으로 넓히면 되고, draft.apply는 키 단위라 재사용 가능.
- P7c: "장치 관리…" 자리, 장치 표시 드롭다운(지금은 활성 장치 이름만).
- P7d: "일반…" 자리, 키 누름 표시 토글 연결(`Coordinator.setPressHudEnabled`).
- P7e: "실행해 보기"·"앱 메뉴에서 고르기"·"장치에서 미리보기" 자리(KeyEditorView/ActionEditorView에 비활성 버튼). draft.work를 그대로 실행 입력으로 쓸 수 있다.
- 종료 시 저장 질문(P7a-review-1 주요 3): applicationShouldTerminate에서 draft 변경이 있으면 설정 창을 앞으로 내고 같은 시트(저장/저장 안 함/취소)를 띄운다. 취소·저장 실패면 종료 취소(reply false), 저장·저장 안 함이면 기존 종료 흐름(24키 끄기 → shutdown). 변경이 없으면 기존대로.
- 알려진 한계: 이 환경에서는 osascript로 Clasp를 앞으로 가져오지 못해 키 입력·텍스트 입력은 직접 시험하지 못했고(AX 버튼 누름·값 읽기만) 키 조합 기록 모니터는 사람이 확인해야 한다.

### 검증 결과
- (구현 직후) 빌드·테스트(CLAUDE.md 명령) 성공, Swift 6 경고 없음. 단위 테스트 SettingsDraftTests 18개 추가(draft 변경 감지·되돌리기, 이름 규칙, 바인딩 삭제, 저장 범위(ui/pause/rejected/extra 보존), 칸 상태, 기본 색, HEX 검증, 동작 편집값 왕복, 키 기록 변환).
- 실행 확인(2026-11-27, Debug, 시작 전 config.json 백업): 메뉴바 "설정…" → 창 열림·"설정 창 열림(키 찾기 켬)" 로그. 격자·우측 편집·하단 요소 목록 확인. Key 0 색 스와치를 AX로 눌러 draft만 바꿈 → "저장하지 않은 변경 있음" 표시, config.json 해시 그대로. "취소" → 색 00E5FF로 복귀, 파일 그대로. 다시 편집 후 "저장" → 로그 "설정 저장", "동기화 요청(전체): 바인딩 변경", "키 편집 저장: 바인딩 4개", 백업 대비 diff는 Key 0 ledColor 한 줄뿐(나머지 보존). 변경 후 닫기 → 시트(저장/저장 안 함/취소), 취소 → 창 유지, 저장 안 함 → 닫힘·파일 변화 없음, 다시 열면 저장된 값. 설치 앱 조회 로그 "색인 501개 중 목록 405개".
- 확인 뒤 config.json을 백업 그대로 복원(해시 일치), Clasp 종료.

### 수정 1 (P7a-review-1)
- 일시 정지 중 키 찾기: Coordinator.handleKey 순서를 설정 창 검사 → 일시 정지 검사로 바꿈.
- 키 하나 편집 Q2: `KeyEdit.appChangeClearsAction`/`replaceApp`(순수, AppChangeTests 4개), SettingsModel.requestApp/pendingApp, KeyEditorView 확인 알림.
- 종료 시 저장 질문: `SettingsModel.askBeforeLeaving`(창 닫기와 공유), `confirmTermination`, ClaspAppDelegate. 실행 확인: 변경 후 종료 요청 → 시트, 취소 → 계속 실행, 다시 종료 → 저장 안 함 → 종료·config.json 변화 없음. Q2 알림·일시 정지 중 키 찾기는 실제 조작 못 해 사용자 확인 필요.
- 2026-11-27 P7a-review-1: 수정 필요. 사용자 결정: 일시 정지 중에도 키 찾기는 한다, 키 하나 편집에도 Q2(앱을 바꾸면 확인 후 동작 지움)를 적용한다. Q4 빈틈: 종료(Cmd+Q) 때 저장 질문 없음
- 2026-11-27 P7a-review-2: 통과(d873e10). 세 가지 모두 반영. 테스트 성공

### 사용자 확인 결과
- 2026-11-27 사용자 확인 1~4 정상(사용자 보고)
  - 1. 빈 키에 키 이름·Lightroom Classic·색·메뉴 동작을 넣고 저장 → 실제 키로 실행되고 LED 켜짐
  - 2. 취소로 되돌아감, 저장하지 않고 닫을 때 질문
  - 3. 설정 창을 연 채 키를 누르면 칸만 선택, 동작·키 누름 표시 없음
  - 4. 대상 앱 목록에 Lightroom Classic(하위 폴더 설치) 나옴
- 사용자가 알린 문제: 설정 창의 위·아래가 절반 가량 잘려 보이지 않음(화면 2560×1440 기준) → 수정 진행(P7a-review-3)

### 수정 2 (P7a 사용자 확인: 설정 창 위·아래 잘림)
- 원인(AX로 확인): 창이 960×672로 열렸는데 하단 "저장" 버튼 위치 y가 창 하단(1127)보다 아래(1116+24)였다. `.frame(minHeight: 640)`가 내용(상단 바 + 격자 6행 544 + 안내 + 하단 바 ≈ 700)보다 작았고 Settings 장면 창은 내용 크기로 정해져 늘릴 수 없어 넘친 부분이 잘렸다.
- 수정: 창 높이를 contentSize 방식(`.windowResizability(.contentSize)`)의 내용 최소 높이로 정해지게 하고 중간 영역(격자+편집)의 `minHeight = idealHeight`(격자 6행·간격·안내·여백 = 612)로 둬서 상단 바·하단 바가 항상 창 안에 들어가게 했다. 격자도 ScrollView에 넣고(폭 600), 화면이 낮아 안 들어가면 `NSScreen.main.visibleFrame.height - 260`으로 최소 높이를 줄여 격자·편집 영역이 스크롤되게 했다. 기능은 그대로.
- 확인(2026-11-27, 화면 5120×1440 좌표): 창 960×733(y 455~1188), 좌측 영역 612(531~1143, 칸 23 하단 1100 < 1143이라 스크롤 없음), "취소/저장" 버튼 y 1154~1178 = 창 안, "키 배치" 상단 바 y 499 = 창 안. 1440×900급 화면에서는 줄어든 높이로 스크롤되는 경로를 코드로만 두었고 실제로 시험하지 못함. 빌드·테스트 성공, config.json 변화 없음.
- 2026-11-27 P7a-review-3: 통과(5f965de). 설정 창 잘림 수정(contentSize, 중간 영역 최소 높이 = 격자 6행 높이, 낮은 화면이면 스크롤). 사용자 재확인 필요. 태그 P7a-pass를 이 커밋 뒤로 옮김
- 2026-11-27 사용자 재확인: 설정 창 위·아래가 잘리지 않고 정상 표시(5f965de 빌드). P7a 사용자 확인 완료

## P7b 여러 키 일괄 지정

### 시작 커밋
ad21184

### 한 일
- 선택: 일반 클릭 = 한 칸, ⌘-클릭 = 추가·제거(마지막 1칸은 못 뺌), 드래그 = 사각형 범위(⌘로 시작하면 기존 선택에 더함). 격자 전체에 DragGesture(minimumDistance 0) 하나를 걸고 좌표로 칸을 계산(`KeyGridGeometry`). 키 찾기(Q5)는 `select`라 항상 한 칸만 선택.
- 우측: 선택이 2칸 이상이면 `BulkEditorView`: "N개 키 선택됨" / "키 16, 17, …" / 대상 앱(8.3 목록 그대로) / LED 색(D10 팔레트 + HEX) / "장치에서 미리보기"(자리, 비활성) / "선택한 키에 적용" / 규칙 안내 문구. 키 이름·동작 없음.
- "여러 값": 선택 키의 앱(bundleId)·색(HEX)이 서로 다르면 앱 칸과 HEX 칸 자리표시에 "여러 값". 바인딩이 없는 키는 "없음" 값으로 세어 다른 값과 섞이면 여러 값. 입력하지 않은 항목은 키별 원래 값 유지.
- 적용(draft만, Q4): `SettingsDraft.applyBulk`. 바인딩 없는 키 + 앱 → 새 바인딩(동작 미지정, 색 = 입력 색 또는 P7a 기본 색 규칙). 바인딩 있는 키 → 앱·색 중 입력한 것만 바꿈. 같은 앱이면 동작·앱 이름 그대로. 적용 뒤 입력을 비움(패널은 draft 값을 다시 보여 줌).
- 바인딩 없는 키에 색만 넣는 경우: 바인딩은 앱 없이 만들 수 없으므로(6.1 app 필수) 그 키는 건너뛰고, 패널에 "바인딩이 없는 키 N개는 대상 앱을 정하지 않으면 색이 적용되지 않습니다"를 미리 표시. 설계와 충돌 없음.
- Q2: 앱 입력이 있고, 그 앱이 다른 bundleId이면서 동작이 있는 선택 키가 1개 이상이면 확인 대화상자("대상 앱을 바꿀까요?" / "선택한 N개 키 중 M개에 동작이 지정되어 있습니다. 대상 앱을 <앱>(으)로 바꾸면 이 K개 키의 동작이 지워집니다. (지운 키는 동작 미지정 상태가 되고 LED가 꺼집니다)" / 취소·바꾸기). M = 동작이 있는 선택 키 수, K = 실제 지워질 키 수(같은 앱인 키는 안 지워져 다를 수 있음; 화면 설계는 둘을 같은 수로 그림). 바꾸기 → 해당 키만 동작 지우고 앱·색 적용, 취소 → 아무것도 적용 안 함. 같은 앱 재지정·색만 바꿈은 확인 없음.
- 저장은 키별 바인딩 그대로(그룹·영역 데이터 없음).
- 파일: Domain/BulkEdit.swift(신규), Domain/SettingsDraft.swift(applyBulk), UI/BulkEditorView.swift(신규), UI/SettingsModel.swift(selectedKeys, 일괄 상태), UI/KeyGridView.swift, UI/SettingsView.swift, ClaspTests/BulkEditTests.swift(신규, 12개).

### 설계와 달라진 점
- 없음. Q2 문구의 M(동작이 있는 키 수)과 지워질 키 수를 구분해 적음(위 참고).

### 사용자 확인 필요 항목
- 실제 조작(이 환경에서는 못 함): ⌘-클릭 추가·제거, 드래그 범위 선택, 일반 클릭으로 한 칸 복귀, 키패드 키를 누르면 여러 선택이 해제되고 그 칸만 선택되는지.
- 일괄 패널 모양(화면 설계 4절), "여러 값" 표시, 적용 → "저장하지 않은 변경 있음" → 저장·취소·닫기 질문.
- Q2 대화상자 문구와 취소(변화 없음)/바꾸기(동작 지움, LED 꺼짐).
- 빈 키 여러 개에 앱+색 적용 → 저장 → 칸에 "동작 미지정"으로 표시.

### 다음 단계로 넘길 것
- DevMenu(DEBUG) 제거는 P7b 범위로 적혀 있었으나 이번 지시에 없어 하지 않음.
- 일괄 패널의 "장치에서 미리보기"는 자리만(P7e).

### 검증 결과
- (구현 직후) 빌드·테스트 성공, Swift 6 경고 없음. BulkEditTests 12개 추가(사각형 범위·좌표→칸·토글, 여러 값, 새 바인딩/기본 색, 색만·앱만 적용, Q2 대상 계산, 확인 후 지우기, 같은 앱 재지정).
- 실행 확인: 못 함. 테스트 호스트로 뜬 Clasp 프로세스(PID 7748)가 종료되지 않아(kill -9도 안 먹음) 새로 실행해 설정 창을 볼 수 없었다. config.json 해시는 작업 전후 동일(ef2ee2e9...). 사용자 확인이 필요하다.
- 2026-11-27 P7b-review-1: 통과(40f1759). 차단·주요 없음. 경미: Xcode 디버거에 붙은 Clasp 프로세스가 남음(사용자가 Xcode에서 정지), DevMenu 정리는 P7e, 화면 조작 시험은 사용자 확인

### 사용자 확인 결과
- 2026-11-27 사용자 확인 1·2 정상(사용자 보고)
  - 1. 빈 키 4개에 앱과 색을 한 번에 넣고 저장 → 동작 미지정이라 LED 꺼짐
  - 2. 동작이 있는 키를 섞어 다른 앱으로 바꾸면 확인 대화상자가 뜨고, 확인하면 동작이 지워짐(Q2)
- P7b 사용자 확인 완료

## P7c 장치 선택 화면

### 시작 커밋
4fb5dcc

### 사용자 결정 (시작 전, 2026-11-27)
- 다른 장치로 바꿀 때 이전 장치(연결돼 있으면)의 LED: D6(종료 시)과 같이 24키에 000000을 쓴 뒤(Save 없음) 연결을 닫고, 새 장치를 연결해 전체 동기화한다

### 한 일
- 장치 선택 화면(설정 창 안, 화면 설계 2절): 좌측 "사용할 장치" 제목·설명, "인식된 장치" 목록(D11 기본 필터, "모든 HID 장치 보기" 토글, 행 = 제품명 / 제조사 · VID · PID / "사용 중" 배지, 기본 필터 안내). 우측 "선택한 장치"(제품명, 제조사, VID / PID, 시리얼 번호("없음 (보고하지 않음)" 또는 값), 인터페이스 "키보드 0x01/0x06 · 벤더 0xFF00/0x01"), 드라이버(SayoDevice 6x4F 하나, VID 0x8089/PID 0x0008이면 자동 제안 + "VID/PID가 6x4F와 같아 자동으로 제안됨", 다르면 "선택 안 함"에서 직접 고름), 응답 확인("다시 확인" + 결과, 실패 시 경고 문구 두 줄), 안내 문구 3줄. 하단 "취소"(선택된 장치가 있을 때만) / "이 장치 사용". 같은 식별 정보 2대 이상이면 경고(7장). 선택한 장치가 연결돼 있지 않으면 목록 위에 경고.
- 응답 확인 채널: 고른 장치의 벤더 인터페이스에만 F11 제품명 요청. 활성 드라이버가 같은 인터페이스를 이미 열고 있으면(IOHIDDevice 입력 콜백이 하나뿐이라 두 번 열면 서로 덮어씀) 그 채널로 요청을 다시 보낸다(`SayoDevice6x4F.confirmResponse`). 그 외에는 임시 채널을 열어 요청 1건을 보내고 곧바로 닫는다(`SayoDevice6x4F.probeResponse`). 장치·드라이버를 고르면 자동으로 확인하고, 다른 것을 고르면 이전 결과는 버린다. 목록의 다른 장치에는 아무것도 보내지 않는다. 열기 실패(0xe00002c5 포함)·응답 없음은 경고로 표시.
- 응답 실패 시 "이 장치 사용"을 누르면 "그래도 사용 / 취소" 시트로 한 번 더 묻는다(7장).
- 여는 곳: 설정 창 상단 장치 표시(버튼)와 "장치 관리…"(활성화). 선택된 장치가 없으면(activeDeviceId 없음 또는 장치 항목 없음) 키 편집 대신 항상 장치 선택 화면. 첫 실행: 메뉴바 아이콘(label) 뷰의 `.task`에서 선택된 장치가 없으면 `openSettings()`로 설정 창을 연다(메뉴 내용은 메뉴를 열기 전에는 만들어지지 않아 label에 둠).
- 같은 장치 판단과 새 항목(`DeviceSelection`, 순수): 기존 devices[].match와 대조(`DeviceIdentity.matches`: 시리얼 저장돼 있으면 VID+PID+시리얼, 없으면 VID+PID+제품명). 일치하면 그 항목을 activeDeviceId로(match·keys·bindings는 그대로, driver만 맞춤), 없으면 새 항목(id = "dev-N", N은 1부터 안 쓴 가장 작은 정수(읽지 못해 제외한 항목의 id도 피함), driver, match = 선택 장치의 식별 정보, keys/bindings 빈 배열). 이미 사용 중인 같은 장치·같은 드라이버면 전환하지 않음(응답 없음·열기 실패로 멈춰 있던 연결만 다시 시도).
- 전환 순서(`KeypadInputModel.useDevice`): ① 저장 선택 반영(BindingStore 원자적 저장, Q4 예외: 버튼으로 바로 실행; 저장 실패면 아무것도 바꾸지 않고 화면에 이유) → ② 이전 드라이버 onKeyEvent 해제 → ③ 이전 장치가 ready면 24키 000000(Save 없음; 연속 3건 실패하면 중단) → ④ 연결 닫기(드라이버 해제) → ⑤ Coordinator·LED 바인딩을 새 장치 것으로 → ⑥ `DeviceCatalog.match` 교체(EventSuppressor 대상 ID가 새 장치의 A·B 이벤트 서비스로 바뀜) → ⑦ 새 장치 연결(6.5) → 전체 LED 동기화 24키(일시 정지 중이면 끈 채, Q3). 전환 뒤 설정 창 편집본(draft)을 새 장치로 다시 만든다.
- 저장 안 한 키 편집(draft)이 있을 때 장치가 바뀌는 선택이면 먼저 저장 / 저장 안 함 / 취소로 묻는다(Q4, 기존 `askBeforeLeaving`).
- P3 임시 코드 제거: `KeypadInputModel.pickDefaultDeviceIfNeeded`(VID/PID로 dev-1 자동 저장)와 호출, `Coordinator.selectDevice`(임시 장치 선택 저장), `ClaspConfig.setActive`, SettingsView의 "선택된 장치가 없어 키를 편집할 수 없습니다" 문구, 상단의 자리 버튼 "P7c에서 제공" 도움말. 기존 config.json(dev-1, 시리얼 포함 match)은 `applyStoredSelection`으로 그대로 동작.
- 파일: 신규 ClaspDevice/{DriverCatalog, DeviceListing}.swift, Clasp/Domain/{DeviceSelection, KeypadInputModel+DeviceSelection}.swift, Clasp/UI/{DeviceChooserModel, DeviceChooserView}.swift, ClaspTests/DeviceSelectionTests.swift(7개), ClaspDeviceTests/DeviceListingTests.swift(5개). 수정 ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift(confirmResponse·probeResponse), Clasp/{ClaspApp, Coordinator/Coordinator, Coordinator/LEDSynchronizer(turnOffAndDetach), Domain/BindingStore(setActive 삭제), Domain/KeypadInputModel, UI/SettingsModel, UI/SettingsView, UI/DeviceDiagnosticsMenu(주석)}.swift. 삭제된 파일 없음.

### 설계와 달라진 점
- 없음. 설계 8.4·D11·7장 그대로. 한 번에 장치 1대만 쓰는 점, 응답 확인이 선택한 장치에만 가는 점 모두 유지.
- 선택 사항으로 정한 것: 화면이 열릴 때 사용 중인 장치만 미리 골라 둔다(그 외 장치는 사용자가 누르기 전에는 고르지 않으므로 확인 요청도 가지 않는다). 장치·드라이버가 정해지면 "다시 확인"을 누르지 않아도 한 번 자동으로 확인한다.

### 사용자 확인 필요 항목
- 장치 선택 화면 모양(화면 설계 2절과 대조), 상단 장치 표시·"장치 관리…"로 열고 "취소"로 돌아오기.
- 응답 실패 경고와 "그래도 사용" 확인: 6x4F가 아닌 장치(예: Magic Keyboard)를 목록에서 고르고 드라이버를 직접 "SayoDevice 6x4F"로 고르면 확인 요청이 가고 실패 경고가 나온다(실제로 시험하지 않음: 다른 장치에 요청을 보내지 않으려고 이 환경에서는 하지 않았다).
- 장치를 바꿀 때 이전 장치 LED가 꺼지고 새 장치가 동기화되는지: 이 환경에는 6x4F 한 대뿐이라 두 장치 사이 전환은 실제로 못 해 봤다(코드와 로그 경로로만 확인한 것은 같은 장치 선택 시 "전환하지 않음", 설정이 비었을 때 새 항목 만들기와 연결·LED 동기화).
- 저장 안 한 키 편집이 있을 때 장치 선택 → 저장/저장 안 함/취소 시트.

### 다음 단계로 넘길 것
- DeviceDiagnosticsMenu·DevMenu는 P7e에서 정리(이번에는 주석만 바꿈).
- 일시 정지 중 장치 전환의 LED(Q3)는 코드 경로(LEDSynchronizer paused)로만 확인.

### 검증 결과
- 빌드·테스트 성공(DeviceSelectionTests 7, DeviceListingTests 5 추가), Swift 6 경고 없음.
- 실행 확인(2026-11-27, Debug 빌드): (a) 기존 config.json 그대로 실행: 저장된 선택 장치 dev-1 로드 → 6x4F 연결, 응답 확인됨, LED 24/24 읽음, 전체 동기화 24키 성공. (b) config.json을 치우고 실행: "선택된 장치 없음: 설정 창을 장치 선택 화면으로 엶" 후 설정 창이 장치 선택 화면으로 뜸(후보 2개: Magic Keyboard, SayoDevice 6x4F). 6x4F 선택 → 드라이버 자동 제안, 임시 채널로 응답 확인됨(IOHIDDeviceOpen → 응답 → 채널 닫음), 시리얼 보고함(0379D034…) → "이 장치 사용" → devices에 dev-1 새 항목(driver sayodevice-6x4f, match 시리얼 포함, keys/bindings 빈 배열) 저장 → 연결·전체 동기화 성공 → 키 편집 화면으로 전환. "장치 관리…"로 다시 열면 "사용 중" 배지, 활성 드라이버 채널로 응답 확인됨, 같은 장치 "이 장치 사용"은 "전환하지 않음". 
- config.json은 시작 전에 백업(/tmp/clasp-bak/config.json)했다가 실행 확인 뒤 원래 경로로 복원. SHA-256 a39ecb58ebf4f36aa33a632efe8ff672c1610cc8464e72820699ad8af26e68f7이 작업 전·복원 후 같음(테스트 실행 뒤에도 같음). 실행한 Clasp는 종료함(종료 AppleScript가 먹지 않아 kill로 끝냈으므로 키 LED는 꺼진 채이고 Clasp를 다시 실행하면 동기화된다). Xcode 디버거에 붙은 이전 Clasp 프로세스(PID 8606)는 그대로 남아 있다(이전 단계부터).
- 2026-11-27 P7c-review-1: 통과(c9b4d7b). 차단·주요 없음. 메인 세션이 종료 경로를 직접 확인(PID 지정 terminate → 24키 끔 후 정상 종료). 두 장치 전환은 장치가 한 대라 미실행

### 사용자 확인 결과
- 2026-11-27 사용자 확인 1~3 정상(사용자 보고)
  - 1. config.json을 백업 후 지우고 실행 → 장치 선택 화면이 먼저 뜸(D11 첫 실행)
  - 2. SayoDevice 6x4F 선택 → 응답 확인됨 → "이 장치 사용" 후 키 편집 화면
  - 3. 백업한 config.json을 되돌림
- 두 장치 사이 전환·이전 장치 LED 끄기·응답 실패 경고는 장치가 한 대라 확인하지 않음(다른 장치가 생기면 확인)
- P7c 사용자 확인 완료

## P7d 일반 화면, 메뉴바 메뉴, 권한 흐름

### 시작 커밋
321f27b

### 한 일
- 일반 화면(GeneralSettingsView): 설정 창 "일반…" 활성화. 키 누름 표시(ui.pressHud)·로그인 시 실행·일시 정지 이어가기(pause.keepOnRelaunch). 저장 버튼 없이 즉시 반영·저장(Coordinator.setPressHudEnabled / 새 setKeepPauseOnRelaunch → persist). 메뉴바 "키 누름 표시"와 같은 config 값을 읽어 한쪽에서 바꾸면 다른 쪽도 바뀜
- 로그인 시 실행(LoginItemModel): SMAppService.mainApp register/unregister, 설정 파일에 두지 않음, 앱이 스스로 등록하지 않음. 화면을 열 때 status 읽음. notRegistered/enabled/requiresApproval(로그인 항목 열기 버튼)/notFound 표시, 실패는 화면·ui 로그
- 권한 흐름: KeypadInputModel.recheckPermissions(trigger:) — 트리거는 메뉴 열림·앱 활성화(didBecomeActive)·설정 창 표시·장치 목록 변화(모두 이벤트, 폴링 없음). 마지막 탭 생성 시도 때와 권한 상태(AXIsProcessTrusted, IOHIDCheckAccess(ListenEvent), CGPreflightListenEventAccess)가 달라졌을 때만 탭을 다시 만든다(TapRetryPolicy 순수 함수). 권한 없는 동안 반복·로그 반복 없음. 시작 시 권한 상태 로그 유지 + 탭 시도 결과 로그, 입력 차단 상태가 바뀔 때만 로그
- 메뉴바 메뉴(8.1·화면 설계 1절): 장치 이름·연결 상태, 입력 차단 상태, (권한 없음이면 안내 2줄+"시스템 설정 열기…"), 일시 정지 안내, 경고 줄(중복 장치·쓰기 에코 경고·설정 파일 문제), 키 누름 표시, 일시 정지/다시 시작, 설정…, "Clasp 종료"
- 아이콘 4상태(MenuBarStatus 순수 함수, 테스트): 우선순위 경고 > 일시 정지 > 장치 미연결 > 평상시. 경고 = 손쉬운 사용 권한 없음 / 탭 생성 실패·비공개 심볼 없음 / 쓰기 에코 실패 / 설정 파일 문제 / 같은 장치 2대 이상. 입력 차단을 DEBUG에서 일부러 끈 상태는 경고 아님. 심볼: keyboard / keyboard.badge.ellipsis / exclamationmark.triangle / pause.circle
- 개발용 항목은 #if DEBUG "개발" 하위 메뉴로 이동(손쉬운 사용 요청, 장치 진단·LED 시험, 이벤트 서비스 ID, 입력 차단·진단 로그 토글, 키 누름 표시 미리보기, 메뉴 구조 덤프). KeypadInputModel의 진단 메소드·setBlocking·setDiagnostics·-ClaspCaptureP3, AccessibilityPermission.request도 DEBUG. Release에서는 blockingEnabled가 항상 true(D1-R1)

### 설계와 달라진 점
- 권한 변화 감지는 이벤트 기반(메뉴 열림·앱 활성화·설정 창 표시·장치 변화)만 쓴다. 문서화된 권한 변경 알림은 DocumentationSearch에서 찾지 못했다. 한계: 시스템 설정에서 허용한 직후에는 Clasp가 활성화되거나 메뉴를 열기 전에는 알 수 없다(그 사이 입력 차단 안 됨). 비공식 분산 알림(com.apple.accessibility.api)은 문서화되지 않았고 이 OS에서 오는지 확인하지 못해 쓰지 않았다. 이전과 달라진 점: 메뉴 열림에 더해 앱 활성화·설정 창 표시·장치 변화가 트리거이고, 권한 상태가 안 바뀌면 재시도하지 않는다
- 메뉴에는 "시스템 설정 열기…"만 둠(화면 설계 C). 권한 프롬프트 요청은 DEBUG 개발 메뉴에만 남김. 한 번도 프롬프트가 뜬 적 없는 빌드는 시스템 설정 목록에 Clasp가 없을 수 있다([미확인], P0에서는 프롬프트로 허용함)
- 메뉴 "종료" 문구를 화면 설계대로 "Clasp 종료"로 바꿈

### 사용자 확인 필요 항목
- 1. 로그인 시 실행 켜기: 일반 화면 토글을 켜고 상태가 "켜짐"(또는 승인 필요)으로 나오는지, 시스템 설정 > 일반 > 로그인 항목에 Clasp가 생기는지. 실측에서 등록 전 status가 notFound로 나왔다(Debug 빌드, DerivedData 경로). 이게 정상인지는 [미확인]이라 켠 결과를 보고 알려 주세요. 끄면 해제되는지도
- 2. 키 누름 표시·일시 정지 이어가기 토글 후 재실행해도 유지되는지, 메뉴바 항목과 같은 값인지
- 3. 손쉬운 사용 권한을 끈 상태로 실행: 아이콘이 경고 모양, 메뉴에 "손쉬운 사용 권한 필요", 설정 창 배너. 시스템 설정에서 허용한 뒤 Clasp를 클릭하거나 메뉴를 열면 재실행 없이 "입력 차단 동작 중"이 되는지(이 환경에서 권한을 끌 수 없어 실제로는 시험하지 않음)
- 4. 입력 모니터링 권한이 필요한지(F13, 설계 5.4): 위 3의 상태에서 손쉬운 사용만 허용했을 때 탭이 만들어지는지, 입력 모니터링 요청 창이 따로 뜨는지(앱은 입력 모니터링을 요청하지 않는다)

### 다음 단계로 넘길 것
- 앱 플러그인 버튼은 자리만(P7e). 제안 ①②③은 P7e

### 설계와 달라진 점

### 사용자 확인 필요 항목

### 다음 단계로 넘길 것

### 검증 결과
- 빌드·테스트 성공(MenuBarStatusTests 추가), Release 구성 빌드 성공, Swift 6 경고 없음
- Release 바이너리 문자열 검사(grep -a): "LED 시험", "메뉴 구조 덤프", "키 누름 표시 미리보기", "진단 로그", "손쉬운 사용 권한 요청", "장치 정보", "개발", ClaspCaptureP3, previewPressHud 모두 0건. Debug 빌드에는 모두 있음. "시스템 설정 열기", "손쉬운 사용 권한 필요"는 Release에도 있음
- 실행 확인(Debug, System Events로 조작): 메뉴 항목 = 장치 줄, 입력 차단 줄, 키 누름 표시, 일시 정지, 개발, 설정…, Clasp 종료. 일반 화면에서 키 누름 표시·일시 정지 이어가기 토글 즉시 config.json 반영(로그 "키 누름 표시 끔/켬", "일시 정지 이어가기 끔"), 메뉴 바로가기 값과 연동(메뉴에서 켜면 화면 토글 1). 로그인 항목 상태 읽음(notFound 표시, 등록하지 않음). 시작 로그 예: `권한 상태(시작): AXIsProcessTrusted=true IOHIDCheckAccess(ListenEvent)=0 CGPreflightListenEventAccess=true` → `이벤트 탭 시작` → `이벤트 탭 시도 결과(시작): active`. 권한 없음 경로는 실행 확인 못 함(순수 함수 테스트만)
- config.json 백업 후 복원, SHA-256 a39ecb58...68f7 작업 전·후 같음. 실행한 Clasp는 "Clasp 종료" 메뉴로 종료(PID 지정 확인)
- 2026-11-27 P7d-review-1: 통과(7ac47c6). 차단·주요 없음. 메인 세션이 Release 바이너리 심볼로 개발 메뉴 제거 확인. 경미 3건(권한 허용 직후 감지 한계, Release 권한 프롬프트 없음, 로그인 항목 notFound)은 사용자 확인 1·4에서 본다

### 사용자 확인 결과
- 2026-11-27 사용자 확인 1~4 수행(사용자 보고 "모두 확인"). 이후 사용자가 "LED가 하나도 안 켜진다"고 알림 → 메인 세션 로그 분석:
  - 확인 4에서 권한을 초기화한 뒤 시작(23:54:21): AXIsProcessTrusted=false, IOHIDCheckAccess(ListenEvent)=1(거부), CGPreflightListenEventAccess=false. 이벤트 탭 생성 실패
  - 같은 시각 `IOHIDDeviceOpen 실패 0xe00002e2`(kIOReturnNotPermitted): 키패드 벤더 인터페이스(B)를 열지 못함 → LED 쓰기·키 리포트 수신 불가
  - 23:54:45 메뉴를 열자 손쉬운 사용 true(입력 모니터링은 계속 1)로 이벤트 탭 active → 입력 차단은 재실행 없이 시작됨
  - 이후 장치 열기를 다시 시도하지 않아 연결되지 않은 상태가 이어짐(일시 정지/해제 동기화도 쓸 장치 없음)
  - 결론(F13 관련): 이벤트 탭(입력 차단)은 손쉬운 사용만으로 된다. 키패드 열기(IOHIDDeviceOpen, LED·키 리포트)에는 입력 모니터링 권한이 필요하다
  - 현재 코드의 빈 곳: 입력 모니터링을 요청하지 않음(요청 창 없음), 0xe00002e2를 권한 문제로 안내하지 않음, 권한이 생겨도 장치 열기를 다시 시도하지 않음
  - 참고: 장치가 연결돼도 지금 config.json 기준으로는 LED가 모두 꺼지는 것이 정상이다(Lightroom·Logic 미실행, Finder 키 8~11은 동작 없음)
- 처리 방식은 설계 5.4 변경 사항이라 Chat 대화방에서 정한다(입력 모니터링 요청 여부, 권한 안내·아이콘 경고 포함, 권한이 생기면 다시 열기)

## P7e 제안 ①~③: 앱 메뉴에서 고르기, 실행해 보기, 장치에서 미리보기

### 시작 커밋
aae8fdd

### 한 일
- ① 앱 메뉴에서 고르기: `MenuTreeBuilder`(순수, Domain/MenuTree.swift)가 MenuNavigator로 트리를 만들고 `MenuTreeReader`(AX, @concurrent)가 읽는다. 시트(`MenuPickerView`/`MenuPickerModel`)에 계층 목록, "다시 읽기", "5초 뒤 읽기"(그 사이 사용자가 대상 앱을 앞에 둠). 직접 입력 유지. 대상 앱 미실행·손쉬운 사용 없음이면 버튼 비활성+이유 표시. 대상 앱을 활성화하지 않음. DevMenu의 메뉴 구조 덤프와 DevMenuModel 제거(MenuDumper는 테스트가 써서 남김)
- ② 실행해 보기: `TrialRunner`(Coordinator/TrialRunner.swift)가 대상 앱 활성화(`NSApp.yieldActivation(to:)` + `NSRunningApplication.activate()`) → 최전면 확인(2초 한도, 50ms 간격) → 150ms 여유 → 기존 ActionExecutor(최전면 확인 포함). 결과(실행됨/실패 이유)를 설정 창 우측 하단에 표시. 가능 여부는 `TrialRunPolicy`(순수)
- ③ 장치에서 미리보기: `LEDPreviewState`(순수 전이)+`LEDPolicy.target(preview:)` 우선 적용+`LEDSynchronizer.startPreview/cancelPreview`. 3초 뒤 목표 상태로 복귀, Save 없음. `Coordinator`에 previewAvailability/startLEDPreview/cancelLEDPreview. 일괄 패널에도 버튼 연결
- 테스트: MenuTreeTests, TrialRunTests, LEDPreviewTests 추가(전체 통과)

### 정한 것(설계에 없어 판단한 항목)
- ① 목록: 구분선 제외, 메뉴 막대 항목·하위 메뉴가 있는 항목은 고를 수 없음(펼치기만). 고를 수 있는 것은 하위 메뉴 없는 항목. 같은 단계의 같은 제목 둘째 이후(resolve가 첫째를 고름)와 제목 앞뒤 공백(동작 편집이 공백을 잘라 정확 일치가 깨짐)은 회색으로 고를 수 없음. 비활성 항목은 "(지금 비활성)" 표시 후 고를 수 있음(선택 상태에 따라 실행 때는 켜질 수 있어서). 보장: 고를 수 있는 모든 경로를 MenuPathResolver가 찾음(비활성은 마지막 단계에서 .disabled) — 순수 테스트 `everySelectablePathResolvesToItsItem`
- ① 뒤에 있는 앱: 설정 창이 앞이라 대상 앱은 항상 뒤에 있는 채로 읽게 됨(P1b: Lightroom 파일 메뉴 4개). 그래서 읽은 시점에 대상 앱이 최전면이었는지 표시하고, 아니면 "지금 보이는 항목만 나옴 … 앞에 두고 읽으세요" 안내. "5초 뒤 읽기"는 이 안내를 실행하는 수단(5초는 근거 없는 개발 중 값 [미확인])
- ② 일시 정지(Q3): 막지 않음. 근거: Q3의 "동작 실행 없음"은 키패드 누름 처리, 실행해 보기는 설정 창의 버튼이고 Q4·Q5가 동작 확인 수단으로 지정함. ③은 반대로 일시 정지 중 비활성(Q3 "LED 전부 끔"이 명시, 켜면 규칙과 충돌) — 두 쪽이 다르므로 사용자 확인 필요
- ② 실행 뒤 설정 창으로 돌아오지 않음: 활성화 코드를 ② 한 곳에만 두고, 동작 결과를 대상 앱에서 볼 수 있게. 결과는 설정 창에 남음(키를 바꾸거나 창을 닫으면 지움). 키 누름 표시(D13)는 띄우지 않음
- ② 상수: activationTimeout 2초, pollInterval 50ms, settleDelay 150ms는 측정 근거 없음 [미확인]. Finder에서 활성화는 약 0.2초 안에 끝남(로그). Logic·Lightroom 실측 필요
- ③ 상수: 미리보기 3초(설계 "몇 초"), 근거 없음 [미확인]
- ③ 일괄 패널: 6.2가 ledPreview를 한 키로 정의해서 선택한 키 중 가장 작은 번호 하나에만 켜고, 그 키 번호를 화면에 알림
- ③ 겹침: 새 미리보기가 오면 앞 타이머를 취소하고(번호로 구분), 같은 쓰기 차례에서 앞 키는 목표로 되돌리고 새 키를 켬(키 번호 오름차순으로 씀, "앞 키 먼저"는 보장하지 않음). 미리보기 중 앱 실행·종료 알림은 미리보기 키를 덮어쓰지 않고, 끝나면 그 시점의 목표로 되돌림. 장치 해제·일시 정지·종료·장치 전환에서는 미리보기를 버림(종료·전환의 24키 끄기가 미리보기 색도 끔). 설정 창 닫힘에서 바로 되돌림(최소화는 유지, 3초 뒤 자동 복귀)
- effect는 `LEDEffect?`(지금 steady만)로 자리만. 효과 필드 쓰기 없음

### 설계와 달라진 점
- 일괄 패널 미리보기가 키 하나만 켬(6.2 단일 키 정의를 따른 결과). 여러 키를 켜려면 6.2를 배열로 바꿔야 함
- 그 외 없음

### D2 검사
`grep -rnE 'activate\(|openApplication|NSWorkspace.shared.open|AXRaise|kAXFrontmost|yieldActivation' Clasp` 결과:
- Clasp 자신의 창: ClaspApp.swift:54, SettingsModel.swift:168(종료 확인), MenuBarContent.swift:97 `NSApp.activate()`
- 대상 앱 활성화: TrialRunner.swift:29-30(yieldActivation + activate) 한 곳뿐
- AccessibilityPermission.swift:46 `NSWorkspace.shared.open(url)`은 시스템 설정 URL(대상 앱 아님)

### 사용자 확인 필요 항목
1. 설정 창에서 Logic Pro·Lightroom을 실행한 상태로 동작이 있는 키 선택 → "실행해 보기": 대상 앱이 앞으로 나오고 동작이 실행되는지, Logic ⌘B처럼 포커스 의존 동작이 활성화 직후에도 먹는지(150ms 여유가 모자라면 알려 주기)
2. 메뉴 동작 키에서 "앱 메뉴에서 고르기": Lightroom을 뒤에 둔 채 읽으면 파일 메뉴가 4개만 보이는지, "5초 뒤 읽기"를 누르고 Lightroom을 앞에 두면 26개가 나오는지, 고른 경로로 실행해 보기가 되는지
3. "장치에서 미리보기": 3초 켜졌다가 원래대로 돌아가는지, 대상 앱이 실행 중인 키에서 미리보기 중 앱을 종료해도 3초 뒤 목표로 정리되는지, 설정 창을 닫으면 바로 꺼지는지
4. 일시 정지 중 실행해 보기는 되고 미리보기는 안 되는 구분이 맞는지
5. 5초·2초·150ms·3초 상수가 쓸 만한지

### 다음 단계로 넘길 것
- P7f·P7g: `LEDPreview.effect`와 `LEDPolicy.target`(색만 다룸)·`LEDBinding`에 효과 필드를 넣을 때 미리보기가 효과를 쓰도록 연결. 효과 쓰기가 들어오면 `LEDSynchronizer`의 changedKeys 비교(색만 비교)를 색+효과로 확장해야 함
- 설정 창 최소화(windowHidden)에서는 미리보기를 취소하지 않음(3초 뒤 자동 복귀)
- 실행 확인에서 본 기존 동작: 설정 창이 key가 아닌 채로 열리면(자동화로 메뉴 클릭 시) windowShown이 호출되지 않아 우측이 "불러오는 중…"으로 남음. 사용자 조작에서는 NSApp.activate()로 key가 되어 문제없음. P7a 쪽 동작이라 고치지 않음

### 실행 확인
- Debug 빌드를 실행하고 System Events로 조작. config.json 백업(/tmp) 후 시험용으로 키 0을 Finder ⌃⌥⇧J로 바꿔 실행, 끝나고 원본 복원, SHA-256 31ad8573…809e 작업 전·후 같음. Clasp는 PID로 종료
- ③ 로그: `미리보기 시작 keyID=0 00E5FF` → 쓰기 1건 → 3초 뒤 `미리보기 끝(시간)` → `0=000000`로 복귀. 연속 클릭(같은 키 색 변경)에서 첫 타이머가 새 미리보기를 끄지 않음(3.1초 뒤 한 번만 복귀). 창 닫힘 → `미리보기 취소(설정 창 닫힘)` → 복귀 쓰기
- ② Finder(뒤에 있음)로 ⌃⌥⇧J: 활성화 요청 → 성공, Finder 최전면, 설정 창에 "실행해 보기: 실행됨". 메뉴 동작도 ① 시트에서 고른 경로 `파일 › 새로운 Finder 윈도우`로 성공(Finder 새 창은 닫음)
- ① Finder 메뉴를 읽어 계층 목록(Apple, Finder, 파일 …) 표시, "지금 보이는 항목만" 안내 표시, 항목을 누르면 경로가 메뉴 경로 칸에 들어가고 시트가 닫힘
- 못 한 것: 실패 결과 표시(순수 테스트만), 제한 시간 초과, 장치 해제·일시 정지 중 미리보기, 여러 키 일괄 패널 미리보기, 격자 클릭 선택(자동화로 안 됨), Logic·Lightroom 실제 앱

### 검증 결과
- 2026-11-28 P7e-review-1: 통과(3e256a5). 차단·주요 없음. 대상 앱 활성화는 TrialRunner 한 곳(D2 예외). 경미 3건: 일시 정지 중 ②는 되고 ③은 안 됨(사용자 확인), 일괄 미리보기는 한 키, "불러오는 중" 잔류(자동화만)

### 사용자 확인 결과
- 2026-11-28 사용자 확인 1~3 정상(사용자 보고)
  - 1. Lightroom Classic에서 "앱 메뉴에서 고르기"로 프리셋을 골라 저장 → 실제 키로 실행됨
  - 2. 저장하지 않은 상태에서 "실행해 보기"가 바뀐 내용으로 실행됨
  - 3. 라벨 키에서 팔레트 색 미리보기 확인(잘 보이는 색 기록은 Chat에서 D10 확정용으로 사용자가 정리)
- 사용자가 알린 점: 설정 창이 ⌘Tab(앱 전환기)에 나타나지 않음. 원인: Clasp는 LSUIElement(Dock 아이콘 없음, N1) 앱이라 앱 전환기에 나오지 않는다(macOS 동작). 바꾸려면 설정 창이 열린 동안만 활성화 정책을 .regular로 바꾸는 등 N1과 관계된 설계 결정이 필요 → 사용자에게 물음
- P7e 사용자 확인 완료
- 2026-11-28 사용자 결정: 설정 창이 열린 동안만 일반 앱(.regular)으로 바꿔 ⌘Tab·Dock에 나오게 하고, 창을 닫으면 메뉴바 앱(.accessory)으로 돌아간다(N1 예외. 설계 문구는 Chat에서 고침) → 수정 진행(P7e-review-2)

### P7e 수정: 설정 창이 열린 동안 ⌘Tab·Dock에 표시
- 한 일: `ActivationPolicyController`(UI/ActivationPolicyController.swift)가 활성화 정책을 바꾸는 유일한 곳. `SettingsModel.windowShown` → .regular, `windowClosed` → 다음 런루프에서 .accessory(창이 닫힌 뒤라 다른 앱 포커스를 빼앗지 않음, 그 사이 창이 다시 보이면 유지). 기존 NSApp.activate 흐름은 그대로. LSUIElement 그대로
- 정한 것: 최소화는 .regular 유지(Dock에서 다시 열 수 있게). Dock 아이콘 클릭(`applicationShouldHandleReopen`)은 최소화된 설정 창을 다시 보이고 앞으로 냄. 앱 메뉴 막대는 .regular인 동안 시스템 기본 메뉴(종료 ⌘Q → 기존 applicationShouldTerminate 흐름)가 나옴. Dock 아이콘 이미지는 손대지 않음
- 확인: 빌드·테스트 통과. 실행 로그 `활성화 정책 regular 설정 성공`(창 열림) → `설정 창 닫힘` → `활성화 정책 accessory 설정 성공`. config.json 해시 작업 전후 같음, PID로 종료. lsappinfo 출력은 이 환경에서 NULL이라 판단 근거로 못 씀
- 못 한 것: ⌘Tab 목록 직접 확인, .regular 상태에서 실행해 보기(②) 실행, Dock 클릭 재열기, 종료 질문 겹침(코드상 종료 흐름은 변경 없음). 사용자 확인 필요
- 2026-11-28 P7e-review-2: 통과(b771bc5). 설정 창이 열린 동안 .regular, 닫으면 .accessory. 사용자 재확인 필요. 태그 P7e-pass를 이 커밋 뒤로 옮김
- 2026-11-28 사용자 재확인(⌘Tab 표시): 1~3 정상(설정 창이 열린 동안 ⌘Tab에 나옴, 닫으면 Dock·⌘Tab에서 빠짐, 설정 창을 연 채 실행해 보기 정상). 4(최소화 후 Dock으로 다시 열기)는 설정 창에 최소화가 없어 확인 불가 — 사용자 결정으로 수정하지 않음. P7e 사용자 확인 완료

## P7f LED 효과 장치 확인 (관문)

### 시작 커밋
47eef64

### [먼저] 확인
- docs/clasp-design.md 버전 **0.23** 확인(D14 LED 효과, D15 앱 열기 동작, F17, P7f~P7h 추가). 0.23 미만 아님 → 진행. (작업트리에 사용자의 미커밋 수정 있음.)
- [먼저] CLAUDE.md 수정(D1~D14→D1~D15, D2 줄 교체) + 커밋 지시는 **사용자 결정으로 취소**: "CLAUDE.md는 수정하지마". **CLAUDE.md 미변경.** (오케스트레이터 편집 범위 docs/** + 직접 코딩 금지와의 충돌도 보고했고, 사용자가 비수정을 선택.) CLAUDE.md의 "D1~D14"·기존 D2 문구는 그대로 남음(설계 v0.23/D15/P7h와의 차이는 설계 문서를 따름).
- 이 단계의 작업 방식은 오케스트레이터/implementer/verifier 분리 + 최종 판단 오케스트레이터(CLAUDE.md 작업 방식 + 이번 지시)를 따른다.

### 한 일 (P7f 구현 — implementer)
- **ClaspDevice/KeypadDevice.swift**: `DeviceLEDEffect`(F17: `lightMode` [23]하위4 / `trigger` [24] / `onTime` [25] / `offTime` [26], nil=보존; `.steady` LM0/Trigger0; `.blink` LM8/Trigger0 + `blinkOnTime`/`blinkOffTime`; **끔=steady+000000**), `LEDState`(색+효과; `.off`), `KeypadDevice.ledState: [Int: LEDState]`, `setLED(keyID:color:)`→steady + `setLED(keyID:color:effect:)`. **앱 쪽 `LEDEffect`(.steady)와 이름 분리(모듈 한정).**
- **ClaspDevice/SayoDevice6x4F/FrameCodec.swift**: FrameIndex 23/24/25/26(F17) + `ledEffect(of:)` 읽기 + `patchLEDAndEffect`(RGB+효과 한 번 패치, [23] 하위4만·상위4 보존, [24] Trigger, [25][26] nil 보존/값 변경, 대상 외 바이트 불변, 체크섬 F5 재계산, 섹션0x11). 기존 `patchLED` 하위호환.
- **ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift**: `setLED(color,effect)` 보관 프레임→패치→체크섬→쓰기→에코(1회 재시도,6.6) 한 직렬 블록, **Save 없음(D4)**, `ledState`→`LEDState`, 실패 무효화; `setLED(keyID:color:)`→steady; `setAllLEDsOff`(steady+000000); `readLEDFrame`(읽기만).
- **Clasp/Domain/LEDPolicy.swift**: `changedKeys(current: [Int: LEDState])`, **색+효과 비교**(목표=색+`.steady`). 목표/바인딩은 여전히 색+steady(**P7g ledEffect 연결 안 함**), 끔 steady+000000.
- **Clasp/Domain/PressFlashCandidate.swift**(신규, 순수): pressFlash 후보 **8개**(LightMode BlinkOnce9/BreathingOnce3/FadeIn15/Fadeout14 × Trigger PressLightUp1/PressFadeIn3, D14 P7f 순서), 순환.
- **Clasp/Domain/KeypadInputModel.swift** `#if DEBUG`: "**LED 프레임 읽기**"(키/24키, [23]~[29]+63B+효과+체크섬→led 로그), "**LED 효과 시험**"(Key ID·색·LightMode F17·Trigger0~8·on/off 8ms, Save 없음, 다음 동기화 목표 복구 + `requestLEDResync`), "**pressFlash 후보 순서대로 쓰기**"+"**다음 후보**"(현재 번호, 현재 켜짐 색 유지, 색 모르면 쓰기 안 함, Save 없음, 에코); `Coordinator.requestLEDResync`.
- **Clasp/UI/DeviceDiagnosticsMenu.swift** `#if DEBUG`: 위 메뉴 연결 + F17 표 값 Picker.
- **테스트(신규 16)**: CapturedFrameTests F17(+10, 실측 프레임+대상 바이트 변형만; **F17 값표 오픈소스 유래로 프레임 지어내지 않음**), LEDPolicy 효과비교(+1), PressFlashCandidate(+4 +파일), LEDPolicy/LEDPreview 타입 적응. 기존 의도 유지.
- **범위**: P7g(ledEffect 설정/UI/일괄/미리보기, `pressFlash` 구현·채택)·P7h(D15 `activateApp`/`AppActivator`)·D12 미구현. `config.json`/`schemaVersion` 변화 없음. 비공개 API 변경 없음. **CLAUDE.md 미수정.** **커밋·태그 없음.**

### 설계와 달라진 점
- **켜짐·꺼짐 시간 상수(D14 "P7f에서 장치를 보고 정함"; 이 단계에서 기록)**: `DeviceLEDEffect.blinkOnTime = 100`, `blinkOffTime = 100`. **8ms 단위 → 800ms/800ms.** 근거: 실측 `[24][25][26]=01 64 64`, `0x64=100`(사전 확인 3-1 Key ID 20, F17 `[조사]`). **[23] 속도 상위 2비트는 읽은 값 그대로**(F17). `.blink`는 P7f 진단으로만 쓰고 `LEDPolicy`(앱)엔 아직 연결 안 함(P7g). **실제 깜박임 속도·보기 좋은 값은 사용자 확인(3) 후 조정 [미확인].**
- `DeviceLEDEffect.steady`의 `[25][26]`은 nil(**물리 보존**)이되 `LEDState` 비교는 `.steady`; **steady=LM0/Trigger0, 끔=steady+000000**과 정합(F17/D5/6.3). 
- (설계 문자 vs 실측) 실측 Key ID 20 `[23]=00→LightMode0`, `[24]=01→Trigger1`; F17 표상 "Light Mode=1" 아님. 추측으로 채우지 않음. 
- `pressFlash` `.off` 폴백 버그(켜진 색 000000 덮어쓰기)를 P7f 범위 내 안전 수정(ledState→storedLEDColor→readLEDFrame; 확인 불가 시 쓰기 안 함). 
- 경미(verifier): DEBUG-only 주석 vs 멤버 `#if DEBUG` 불일치, `changedKeys` 주석("P7f 아직 효과 연결 없음"→P7g), setLED 무효화 문자차(쓰기 전 실패는 손상 없음). 
- `CLAUDE.md` "D1~D14"·기존 D2 문구는 사용자 결정으로 **미변경**(설계 v0.23/D15/P7h는 설계 문서를 따름).

### 미확인 (P7f)
- **F17 실제 동작 `[미확인]`**: 효과 필드 위치/값표는 설계 `[조사]` + 실측 `[24][25][26]=01 64 64`; **우리 장치에 효과값 써서 확인 안 함.** `[23]` 상위4(속도2·Color Mode) 실제/위치, `[25][26]` 실제 깜박임, 각 Light Mode/Trigger 동작, **pressFlash 8개 중 채택 조합**, **blink 시간**, "누른 뒤 LED 안 꺼짐" 실기기 확인 → 사용자 확인(P7f 관문) + P7g. 
- 진단 메뉴 실제 GUI 동작·OSLog 스트림·실기기 미실행. `[23]~[26]` 웹 도구 비교(1)은 사용자.

### 검증 결과
- 2026-11-28 P7f-review-1: **통과**(오케스트레이터 최종 판단; verifier 참고 통과). Debug·Release 빌드 Swift 6 경고·오류 0, **전체 225 테스트 통과**(209+16), 회귀 없음. 비공개 API `EventSuppressor` 밖 없음, 리소스 해제 유지, 범위 밖 변경 없음(P7f), 설계와 다른 점 위 기록. 경미 5. docs/reviews/P7f-review-1.md.
- 명령: `xcodebuild ... build|test` Debug/Release + xcode-tools BuildProject/RunAllTests. `xcodebuild` 인프라 경고(DVTAssertions)는 Swift 경고 아님.

### 관문
- **docs/gates/P7f-result.md 양식 작성.** 정지. 사용자 확인(1~6) 후, **고친 설계 v0.23+를 docs/에 덮어쓴 뒤 P7g**. (P7f-pass 태그·커밋 여부는 사용자 확인.)


### P7f 사용자 확인 결과 (이번 확인)
- "관문 다 확인했어." + **추가 관찰: Blink 상태에서 뽑았다꽂으면 Blink 되지 않는 것도.** 
- 해석: **Save 없음(D4/F8) + 재연결 시 ledState 무효화→연결 준비→전체 동기화(6.4/6.5)로 목표 재쓰기**; 진단 시험값은 잔류 안 함. **P7f 모든 바인딩 steady; blink/pressFlash는 P7g 미연결** → 재연결 후 깜박이지 않는 것 정상. 영구 blink는 **P7g `ledEffect=blink` 목표 + 재동기화**(+Clasp Save 안 함). 차단·주요 없음; 수정 불필요. (설계 대조; 추측 아님.) 
- P7f 코드 검증 통과 + 사용자 관문 확인 완료. **P7f `P7f-pass` 태그·커밋 여부, P7g 진행은 사용자 확인(다음 액션) + 설계 문서 v0.23+ 덮어쓰기 후.**

## P7s 설정 창 사이드바 + 키 상세 동작/LED 탭 (화면 구조만)

### 시작 커밋
4d6a53d

### [먼저]
- docs/clasp-design.md **v0.25** ✓(≥0.25). docs/clasp-ui.html **"설계 문서 v0.25 기준"** ✓. (둘 다 사용자 미커밋 수정; 중단·덮어쓰기 조건 아님.) 
- 설계 v0.24/0.25 + clasp-ui에 D14·D15 등이 그려져 있으나, **P7s는 화면 구조만; 기능 무추가; LED 효과=P7g, 앱 열기=P7h; LED 탭=지금 색 설정만.** 
- 작업 방식: 오케스트레이터/implementer/verifier + 최종 판단 오케스트레이터(CLAUDE.md + 이번 지시). 시작 커밋 4d6a53d(+사용자 미커밋 docs/clasp-design·clasp-ui v0.25 보존).

### 한 일 (P7s 구현 — implementer)
- Clasp/UI/SettingsView.swift: 창=**사이드바 + 내용 영역**. 사이드바 **키 배치(기본)/장치/앱 플러그인/일반**. 사이드바 하단 장치명·연결·입력차단·경고+"시스템 설정 열기"(=메뉴바 8.1 `menuBarInput`+`MenuBarStatus`). 키 배치 상단 제목+장치 표시(드롭다운). 권한 배너 내용 상단. 기존 상단 링크·별도 창/시트→사이드바. Q4 하단 유지. N1/CloseGuard/SettingsWindowTracker 연결 유지.
- Clasp/UI/SettingsModel.swift: `SettingsScreen` + `screen`/`effectiveScreen`/`selectScreen`(기존 `showsDeviceChooser`/`showsGeneral`/`deviceChooserRequested`/`generalRequested` 대체; `openDeviceChooser`/`closeDeviceChooser`/`openGeneral`/`closeGeneral`/`deviceSwitched`/`windowClosed` 보존). **`KeyDetailTab`(동작/LED)** `selectedTab` + `selectTab`(기본 동작; **마지막 탭 유지**; 탭·사이드바 이동 draft 유지). draft/Q4 무변경.
- Clasp/UI/KeyEditorView.swift: 키 하나=**머리(탭 밖 D9: 키번호·행·열·대상 앱 실행·LED·키 이름) + 동작/LED 탭 + 공통(바인딩 삭제+저장영역)**. 동작 탭(기본: 앱·종류+편집·②; 동작없음 Q1 주황점). **LED 탭=지금 색 설정만**(D10 팔레트·HEX·③). 3종+동작없음 유지. 
- Clasp/UI/BulkEditorView.swift: 여러 키=**같은 두 탭**; 동작=앱, LED=색만; 선택한 키에 적용; Q2; `applyBulk`/`bulkPlan` 무변경. 
- Clasp/UI/DeviceChooserView.swift, GeneralSettingsView.swift: 사이드바 화면으로 임베드(프레임만; 로직 무변경). **앱 플러그인=L4에서 추가 빈 화면**. 
- ClaspTests/SettingsScreenTests.swift(신규 7): 사이드바 4 전환·장치/일반·장치없음→장치화면·탭 유지·사이드바 이동 draft 구조. 
- 범위: **기능 무추가; P7g(LED 효과)·P7h(앱 열기)·D12/D14/D15 미구현; `config.json`·Coordinator·ClaspDevice·MenuBarStatus·LEDPolicy·SettingsDraft·KeyEdit·BulkEdit·DeviceChooserModel·ActionEditorView·KeyGridView·MenuBarContent·SettingsWindowTracker·ClaspApp 무변경; CLAUDE.md·docs/** 미수정; 커밋·태그 없음.**

### 설계와 다른 점 (P7s)
- `MatchBarStatus`(요구 문구) vs 실제 **`MenuBarStatus`**. 
- `screen/effectiveScreen/selectScreen` + `SettingsScreen` + `KeyDetailTab`. 
- 설계 v0.25 8.2/clasp-ui의 D14·D15·D12·3-1·4절 일부는 P7g/P7h/L4; P7s 구조만. clasp-ui4절 선택 적용 배치/효과 차이(동작 무변경). 
- (clasp-ui 4절 "적용 위치"; `applyBulk` 결합 `BulkInput(app,color)` 무변경.)

### [미확인] (P7s)
- 없음(신규 도입 안 함). GUI 수동·실기기·권한·Q4 시트·alt+tab·키 찾기 표시·②③ 등은 사용자 확인/실행. P7s 알려진 설계차는 위. 

### 검증 결과 (P7s)
- 2026-11-28 P7s-review-1: **통과**(오케스트레이터; verifier 참고 통과). Debug·Release Swift6 경고0, **전체 232 통과**(225+7). 범위 밖 없음, N1/Q5/Q4/draft 유지, 사이드바==메뉴바 원천, 8.1~8.6/clasp-ui v0.25 대조. 경미 4(`MatchBarStatus`, Q5 표시 범위, P7g/P7h/D12 정상, clasp-ui4절). docs/reviews/P7s-review-1.md. **태그·커밋 없음(사용자 확인).**
- `xcodebuild ... test` Debug 232; CLI(+xcode-tools 미사용).

### P7s 사용자 확인 문제 → 수정 루프
- 사용자 확인 1번 실패: "창 크기로 인해 사이드바가 보이지 않음."
- 원인: 창 minWidth(960)가 사이드바(190)+내용을 못 감; DeviceChooserView/GeneralSettingsView의 inner minWidth 960 충돌.
- 1차 수정 implementer 세션(ses_ddee02d22ffesj1Pz09D5D2PgR)이 **사용량 한계로 중단**(보고 미도달). 단, 디스크 코드에는 의도된 수정이 이미 들어 있음(오케스트레이터 확인): SettingsView(창 minWidth=sidebarWidth190+1+contentMinWidth960 단일 상수, 사이드바 fixedSize+layoutPriority, 내용 minWidth0+스크롤), DeviceChooserView/GeneralSettingsView inner minWidth 제거.
- 2차 implementer 세션: 디스크 상태 확인·보완 + 빌드·테스트 + 정직한 보고. 그 후 verifier 재검증.
- 참고: 세션 모델이 바뀌어(subagent는 세션 모델 상속). 기존 free 모델 사용량 한계는 이전 세션 중단 원인.

### [막힌 점] 서브에이전트 반복 실패 — 원인 확정 (2026-11-28)
- 1차: free 모델 사용량 한계. 2~4차: **ECONNRESET**(모델 API 연결 단계, 디스크 무변경).
- **원인(재현 확인)**: 세션 모델이 jan 로컬 서버(127.0.0.1:1337, llama.cpp, **parallel=1**)로 바뀌어 있음(Jan `data/settings.json` `llamacpp_parallel_default_v1="1"`). parallel=1이라 **동시 요청 2건을 재현 테스트 → 둘 다 HTTP:000 연결 리셋**. 서브에이전트 첫 모델 호출이 부모 세션 턴과 겹치면 항상 충돌 → ECONNRESET. 4차도(턴 즉시 종료 후) 재현.
- 작은 요청(비스트리밍/스트리밍)은 정상. 서버 자체 장애 아님. 하드웨어 M5 Max 65GB — parallel 증설 여력 있음.
- **대안**: (1) Jan parallel≥2로 변경 후 재진행(권장, 워크플로 유지) (2) 서브에이전트에 다른 모델 지정 (3) 오케스트레이터가 build/test 직접 실행(일시 편차, 코드 이미 디스크에 존재) — 사용자 결정 대기.
- 2026-11-28: 사용자가 Jan parallel 설정 변경. **동시 요청 2건 재현 테스트 → 둘 다 HTTP:200 정상**(parallel 반영 확인). 5차 implementer 재진행.
- 2026-11-28 18:10 KST: 추가 진단. 5차도 ECONNRESET(09:03:26 UTC). Jan 로그 분석: **로컬 API 프록시에서 동시 2요청 중 1개만 라우팅, 다른 것은 바디 처리 전 연결 리셋**. `router.preset.ini`에 parallel=2 반영(17:55:49) 확인되었으나 **llama.cpp 워커(PID 24611)는 12:31 KST 시작 — 새 설정 미적용**. Jan 로컬 API 서버/앱 재시작 필요. 재시작 후 병렬 재확인 → 6차 재진행.
- 2026-11-28: **환경 변경(사용자 결정): Jan 폐기 → 전용 llama.cpp 서버 직결**. `127.0.0.1:8110`, `--alias qwen3.8-27b`, `--parallel 3 --kv-unified --cont-batching`, ctx 196608, dflash 스펙 데코드. OpenCode 프로바이더 `qwen-llamacpp/qwen3.8-27b` 등록, `/health` OK.
  - ECONNRESET 재현 테스트(동시 2~3요청, 스트리밍 포함): **모두 HTTP 200, 리셋 없음**. Jan 차단 요인 해소.
  - 초기 "시리얼 실행" 관찰은 **테스트 착시**: 동일 프롬프트 2건을 동시 보낸 경우 서버가 **LCP 유사도 슬롯 선택**(f_sim=1.0 > 0.1 임계)으로 바쁜 슬롯에 대기시켜 KV를 재사용(최적화). 서로 다른 프롬프트(A: 500토큰 생성 중 +4s에 B: 50토큰 주입)는 **별도 슬롯에 즉시 병렬**(B 1.7s 완주 < A 6.0s, 로그 slot0+slot2 동시) → 실제 워크플로(메인 세션 vs 서브에이전트, 프롬프트 상이)는 병렬로 동작. 서버 플래그 변경 불필요.
- 2026-11-28: **6차 implementer 개시**. 시작 커밋 `4d6a53d`. 디스크 확인(오케스트레이터): 4개 수정 항목 전부 존재 — SettingsView `sidebarWidth=190`(L36)/`contentMinWidth=960`(L39)/사이드바 `fixedSize+layoutPriority(1)`(L53-55)/내용 `minWidth:0`(L62,64)/창 `minWidth=sidebarWidth+1+contentMinWidth`(L67), DeviceChooserView·GeneralSettingsView inner `minWidth:960` 제거(`maxWidth:.infinity`만). UI 변경분은 전부 staged(HEAD 대비), unstaged는 사용자 docs v0.25 + progress.md.
- 2026-11-28: **6차 implementer 완료**(ses_dde5651d2ffeE04HP1ojv9QGHM): **코드 무변경** — 4개 항목 전부 디스크·staged에 존재(파일:줄 인용 확인). Debug build 성공(Swift6 경고 0), 전체 테스트 **232 통과/0 실패**(225+7), Release build 성공. 참고: 이 머신의 `xcode-select`가 CommandLineTools를 가리켜 CLI 실행이 `xcode-select: error` → 에이전트가 시스템 설정 무변경으로 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` 접두 우회. GUI 시각 확인은 사용자 확인 몫으로 미실행(코드 구조 근거만).
- 2026-11-28: **verifier 재검증**(ses_dde447aa1fferhIXHqnbwCVhx4) → `docs/reviews/P7s-review-2.md`: **통과**(차단·주요 없음). 4개 수정 디스크 존재 재확인(최소 폭 1151, `ClaspApp.swift:89` `.windowResizability(.contentSize)` 유지), 범위 밖 staged 소스 없음(P7g/P7h/L4 기능 grep 무결합), 자체 실행 Debug·Release 경고 0 + 테스트 232 통과(231 + 로그 interleave로 깨진 1=passed 확인), 공통 점검(Swift6 0, 리소스 해제, 7장, 비공개 API `EventSuppressor` 밖 무결합) 전부 확인. 경미: 1차 4건 유지 + 신규 관찰 1(테스트 로그 397줄 interleave, 결과 아님, 조치 불필요).
- **최종 판단(오케스트레이터): 통과** — 사용자 확인 1번 수정(사이드바 가시성) 코드·빌드·테스트 근거로 판정. **커밋·태그 없음(사용자 확인 대기, 기존 관례 유지)**.
- **[사용자 확인] 재안내**: 1번 재확인 — 설정 창을 **최소 크기**로 줄였을 때 사이드바 4항목(키 배치(기본)/장치/앱 플러그인/일반)이 보이는지. 2~5번(마지막 탭 유지, draft 유지, Q4 미저장 안내, 사이드바 상태==메뉴바)도 여전히 미확인.

### P7s 사용자 재확인(2026-11-28) → 아이콘 수정 2라운드
- **사용자 재확인 결과**: 1번(창 크기/사이드바 가시성) **해결 확인**, 2~5번(마지막 탭 유지, draft 유지, Q4 미저장 안내, 사이드바 상태==메뉴바) **정상 확인**. 신규 문제 2건: (a) 사이드바 "키 배치" **아이콘이 안 보임**(설계서엔 있음), (b) 키 배치로 이동 시 로그 오류 `No symbol named 'square.grid.4x3' found in system symbol set`.
- **원인(오케스트레이터 실증)**: `Clasp/UI/SettingsView.swift:83`이 `square.grid.4x3` 사용 — 이 심볼이 이 시스템(macOS 27.2.1) 심볼 세트에 **존재하지 않음**(`NSImage(systemSymbolName:)` nil로 재현 확인). 나머지 3개(`keyboard`·`puzzlepiece.extension`·`gearshape`)는 존재.
- **설계 대조**: `clasp-ui.html` 3절은 "키 배치" 아이콘을 **2열×3열 미니 키 그리드(사각 6개)로 SVG에 직접 그어** SF Symbol 이름을 명시하지 않음. `clasp-design.md`에도 심볼 이름 없음. 정확히 일치할 `square.grid.2x3`도 이 시스템에 존재하지 않음([미확인] 규칙으로 사용자 질의).
- **사용자 결정**: `square.grid.3x2`(존재 확인, 사각 6개, 방향만 3열×2행) 사용.
- **2라운드 개시(2026-11-28)**: 시작 커밋 `4d6a53d`. 범위: `SettingsView.swift:83` 심볼 문자열만 `square.grid.4x3` → `square.grid.3x2`. 수정→재검증 3회 제한의 2회차.
- **2라운드 implementer 완료**: `Clasp/UI/SettingsView.swift:83` 1줄만 변경. Debug·Release 빌드 Swift 6 경고 0, 전체 테스트 **232 통과**(225+7) — implementer 보고.
- **오케스트레이터 diff 실검증**: unstaged 변경분은 해당 1줄뿐, staged(P7s 본체) 무변경.
- **verifier 2라운드: 사용자 취소** — 1줄(아이콘 심볼 문자열) 변경에 전체 재검증은 불필요(사용자 판단, 2026-11-28).
- **최종 판단(오케스트레이터): 통과** — 근거: implementer 빌드·테스트 보고 + 오케스트레이터 diff 실검증 + `square.grid.3x2` 심볼 존재 실증(위 1803줄). **경미 잔여 1건: `square.grid.3x2`의 GUI 시각 확인** — P7g 사용자 확인 시 부수 확인(없으면 P7s 잔여 이슈로 재기록).
- **커밋 + 태그 `P7s-pass`**: 사용자 미커밋 `docs/clasp-design.md`·`docs/clasp-ui.html`(v0.25)은 커밋에서 제외(읽기 전용 보존).

## P7g LED 효과 설정 (D14)

### 시작 커밋
d702d10

### [먼저] (2026-11-28) — 전부 통과
- **P7s 완료 확인** ✓: `Clasp/UI/SettingsView.swift` 사이드바(키 배치(기본)/장치/앱 플러그인/일반) + 키 배치 화면(6×4 격자 + 우측 키 상세 **동작·LED 탭**). `KeyEditorView` ledTab은 지금 색만("LED 효과는 P7g" 주석) — P7g가 채울 구조.
- **설계 문서 v0.25** ✓: `docs/clasp-design.md` L3 `버전: 0.25`. `clasp-ui.html`도 v0.25 기준. (둘 다 사용자 미커밋 수정 → 읽기 전용)
- **D14 = "누르면 반응은 장치 방식"** ✓: L293 "Clasp가 누름에 맞춰 LED를 다시 쓰는 방식은 쓰지 않는다", v0.24 "pressFlash는 장치 방식", `docs/gates/P7f-result.md` "통과 2026-11-28: 장치 방식"(8 후보 전부 조건 만족 `[사용자 확인]`).
- 중단 조건 없음 → **구현 개시**.

- **구현 1차 개시 → 중단**: 첫 구현 에이전트(ses_dddce7ad7ffeJaxeSXGOttUm5F)가 컨텍스트 한도(컴팩션 출력 초과)로 에러 종료 — 소스 변경 0(오케스트레이터 working-tree 실검증). 재개시 시 **2단계로 분할**(읽기 범위·출력 절약 지침 강화): 1단계 도메인·장치(BindingStore ledEffect, D14 변환, LEDPolicy, 미리보기) → 2단계 설정 창 UI.
- **구현 1/2(도메인·장치) 개시**: ses_ddd9f1b8bffeN4PnXTzfQOuCrh. [구현] 1·2·3·5번, UI 제외.
- **구현 1/2 완료 (2026-11-29) — 오케스트레이터 diff 실검증**:
  - 신규 `ClaspDevice/LEDEffect.swift`(+`ClaspDeviceTests/LEDEffectTests.swift`), 수정 `BindingStore`(ledEffect parse·json, schemaVersion 1 유지), `LEDPolicy`(target → 색+효과, 임시 "모두 steady" 제거, changedKeys 색+효과 비교), `LEDPreview`(effect 확장), `LEDSynchronizer`·`Coordinator`(startPreview effect 파라미터), 테스트 3파일.
  - D14 표 값 실검증 일치: 프리셋 25/50/100, ms→÷8 반올림→1~255 클램프, 모양 9/3/15/14, 트리거 1/3, blink=Blink(8)+T0+[25][26], fade는 [25] nil(미변경), steady=lightMode 0+trigger 0(`DeviceLEDEffect.steady`).
  - implementer 보고: Debug 빌드·테스트 **249 통과/0 실패**(232+신규 17), Swift 6 경고 0(로그 2건은 appintents 인프라 경고), Release 빌드 성공. **Release 테스트 실행 불가** — 프로젝트 기존 구성(`ENABLE_TESTABILITY` Debug-only + 기존 테스트 `@testable import`; pbxproj는 이번 변경 없음, P7f부터 Release *빌드*만 확인한 것과 같은 기준) → P7g 기준도 Debug 테스트 + Release 빌드로 정함(설정 변경은 범위 밖).
  - [미확인] 3건(8ms 단위, [23] 상위 비트, [25]가 Blink/Breathing Once 반응 속도 영향)은 표대로 구현 — 사용자 확인 3번 항목에서 실측.
- **구현 2/2(설정 창 UI) 1차 실패**: ses_ddceddbd2ffeCYPgIeE656lQtJ가 컨텍스트 한도(컴팩션 출력 초과)로 에러 종료 — 소스 변경 0(오케스트레이터 working-tree 실검증: run 1 파일만, 18:37 확인).
- **재개 결정 — UI를 2회로 분할** (2026-11-29):
  - **2a**: 키 하나 편집(UI [구현] 4번 단일 키 부분 — KeyEdit 효과 필드, SettingsDraft.apply 효과 전파, KeyEditorView LED 탭 효과 선택·세부, 격자 칸 효과 표시(9절), SettingsModel) + 미리보기 배선(5번 단일 키: `startLEDPreview`에 effect 전달) + 테스트.
  - **2b**: 일괄 지정(UI [구현] 4번 일괄 부분 — BulkInput/applyBulk/bulkPlan 효과, "여러 값"(D8), BulkEditorView 효과 섹션, 규칙 문구 갱신) + 테스트.
  - 프롬프트 방식: **대상 파일 현재 코드 전체를 프롬프트에 임베드**하여 서브에이전트 읽기를 최소화(run 1~2 실패 모두 큰 파일 읽기 + xcodebuild 출력으로 컨텍스트 팽창이 원인). 임베드 코드는 shell로 스크래치 파일(`…/opencode/p7g-2a-embedded.md`, 6파일 926줄)을 만들어 프롬프트가 참조하게 함.
- **구현 2a(키 편집·모델·격자·미리보기 배선) 개시**: ses_ddc752a9effe2y1xNW0jogu9fu. [구현] 4번 단일 키 부분 + 5번 단일 키 미리보기. 2a 대상: `KeyEdit`(LEDEffectEdit)+`SettingsDraft`(apply·CellInfo)+`KeyEditorView`(LED 탭 효과 섹션)+`KeyGridView`(칸 우하단 효과 표시)+`SettingsModel`(previewSingle effect 전달)+`SettingsDraftTests`. 1단계 파일·일괄 지정·docs·커밋 금지.
  - **2a 완료 + 오케스트레이터 실검증**: 보고 261 통과/0 실패(249+신규 12). diff 실검증: 신고한 6파일(`KeyEdit`·`SettingsDraft`·`KeyEditorView`·`KeyGridView`·`SettingsModel`·`SettingsDraftTests`)만 수정, 1단계 파일·범위 밖 변경 없음. `LEDEffectKind`·`LEDEffectEdit`(역매핑/`.normal` 폴백/`problem`), apply에 `ledEffect`, CellInfo에 `effect`, LED 탭 효과 섹션(종류 3칸+세부, fadeIn/fadeOut 속도 숨김), 격자 칸 우하단 `logName`(steady 아님만), previewSingle effect 전달 확인. 설계 편차 1건(합리적, 기록): fadeIn·fadeOut의 저장된 `speed: custom`은 UI 노출 불가라 로드 시 `.normal` 정규화(설계는 이 경로 미명시, 비노출 결정에 부합).
- **구현 2b(일괄 지정) 개시**: ses_ddc4f5d04ffevc03gJGrqT0BeX. [구현] 4번 일괄 부분 + 5번 일괄 미리보기. 2b 대상: `BulkEdit`(BulkInput·요약·plan)+`SettingsDraft`(applyBulk)+`SettingsModel`(bulk 효과 상태·previewBulk)+`BulkEditorView`(LED 탭 효과 섹션·규칙 문구)+`BulkEditTests`. 2a 파일(KeyEditorView/KeyEdit)·1단계 파일·docs·커밋 금지. 임베드 파일 `…/opencode/p7g-2b-embedded.md`(6파일 1358줄).
  - **2b 완료 + 오케스트레이터 실검증**: 보고 266 통과/0 실패(261+신규 6). diff 실검증: 신고한 5파일만 수정(`BulkEdit`·`SettingsDraft`·`SettingsModel`·`BulkEditorView`·`BulkEditTests`), 2a·1단계 파일 미수정. `BulkInput.effect`(nil=불변), `bulkEffect(forKeys:)` BulkValue 요약, `bulkPlan` skip 확장(앱 없이 효과만+바인딩 없으면 skip), `applyBulk`에 효과(기존·새 바인딩), SettingsModel `bulkEffect`/baseline(선택 변경·장치 전환·적용·취소·창 닫힘 시 요약값 초기화), `bulkEffectChanged`/`bulkEffectProblem`/`canApplyBulk` 차단, `previewBulk` effect 전달, BulkEditorView LED 탭 효과 섹션(2a와 동일 구조)+규칙 문구 갱신 확인. 테스트 6개(요약 same/mixed/unset, 효과만 적용·범위 밖 불변, hasChanges, 새 바인딩+효과, Q2 공존, invalid ms 차단). 설계 편차: 없음(참고 1건 — "초기값과 다르면 적용"은 nil=불변 패턴의 최소 해석).
- **검증(verifier) 개시**: ses_ddc23d032ffebPJZdAZVvlfLiL. P7g 전체(run 1+2a+2b, `d702d10`..워크트리) [검증] 5항목 + 공통 점검, 독립 build·test. 수정 금지.
- **검증 결과(verifier)**: **통과**(참고). 차단·주요 0, 경미(참고) 2(테스트 수 재계산 — 266 확인, appintentsmetadataprocessor 인프라 경고 — 무관). Debug build+test(266/0/0)·Release build 성공, Swift 6 코드 경고 0. [검증] 1~5 + 공통 1~6 전부 확인. 못 한 것: 실기기 실측([미확인] 3건 → 사용자 확인 2·3번), Release 테스트(기존 구성), GUI 시각 확인.
- **최종 판단: 통과**. `docs/reviews/P7g-review-1.md` 기록. 커밋 + 태그 `P7g-pass` → [사용자 확인] 안내 후 정지.
- **설계와 달라진 점 (P7g 전체)**:
  - (a) 2a: fadeIn·fadeOut의 저장된 `speed: custom`(수동 편집 config 경로)은 로드 시 `.normal`로 정규화 — 속도 UI 비노출 결정에 부합, 설계 미명시 경로.
  - (b) 2b: 일괄 효과 편집 상태는 "초기값과 다르면 적용"(nil=불변) — app/color 패턴의 최소 해석, D8 "여러 값" 문구와 양립.

### P7g 사용자 확인 결과 (2026-11-29) — 수정 루프 개시

사용자 확인 보고(6 항목):
- **B1 [차단] "누르면 반응" 효과 실제 동작 안 함**: "LED 효과 중 누르면 반응에서 '한 번 깜박' 등 모든 효과가 안됨. '한 번 숨쉬기'는 설정할 땐 동작하지만 실제 앱에서 쓰면 깜박거림." P7f 관문에서 8개 후보 전부 조건 만족(진단 키 20, [25][26]=100/100 보존)이었으므로 **앱 플로우(색+효과 한 프레임) vs P7f 진단 플로우(효과만, 이미 켜진 키) 간 장치 레벨 차이**. 코드 체인(LEDEffectEdit→draft→save→parse→LEDPolicy→LEDSynchronizer→setLED→FrameCodec)은 전체 정독으로 정합 확인 — [미확인] 실제 장치 사실. 잔여 후보: (a) blinkOnce/breathingOnce의 [25]=speed.ticks(50) vs P7f 보존값(100), (b) 색+효과 동시 쓰기 컨텍스트, (c) 키별 차이(P7f는 키 20만). 사용자 상세 + DEBUG 프레임 리드백 필요.
- **B2 [주요] LED 효과 선택 시 UI 깨짐**: "설정 창의 LED 효과 중 '켜짐 유지'가 아닌 다른 옵션을 선택하면 UI가 깨짐. 컴포넌트 모양이 달라서 밀려남." KeyEditorView LED 탭 effectSection(속도·세부 필드 등장 시 레이아웃). BulkEditorView effectSection도 동일 구조라 함께 점검.
- **B3 [참고]**: "'계속 깜박임'은 옵션이 바르게 동작함." — blink(8,T0) 장치 효과 정상.
- **B4 [주요] 일괄 효과 변경 안 됨 + 저장 비활성**: "여러 키 지정 후 LED 효과 변경 안됨. '저장' 버튼 활성화 안됨." — 코드 정독 결과: **바인딩 있는 키**는 효과 일괄 적용 정상(`applyBulk`→`b.ledEffect`→hasChanges→저장 활성). **바인딩 없는 키 + 앱 없이 효과만**이면 `applyBulk`가 전부 skip(D8 규칙 "바인딩은 앱 없이 만들 수 없음") → draft 불변 → 저장 비활성. 적용 버튼은 활성화되므로 클릭해도 조용히 아무 일 없음. 오렌지 안내 문구는 "색"만 언급(효과 누락). 사용자 정확한 재현 절차(바인딩 여부, 적용 클릭 여부, 오렌지 문구 표시 여부) 확인 필요.
- **B5 [참고] 미리보기 약 3초**: 설계 6.2(미리보기 3초)와 일치 → **그대로 유지**(사용자가 바꿀 때까지).
- → 다음: 사용자 B1·B4 상세 질의, B2 레이아웃 조사, 확인된 원인대로 implementer 수정 지시 → 오케스트레이터 검증(2에이전트 모델 첫 적용).

## 작업 방식 개편: 3에이전트 → 2에이전트 (2026-11-29, 사용자 지시)

사용자 지시로 검증 에이전트(verifier)를 오케스트레이터에 흡수. 이제 **2에이전트**: **오케스트레이터**(메인 세션 — 오케스트레이션 + **검증 자체 실행**(빌드·테스트, diff, 설계 대조, 공통 점검) + 최종 판단) / **implementer**(구현만).
- `AGENTS.md` "작업 방식" 전면 수정: 역할 테이블 2행, 피드백 루프(오케스트레이터 검증→implementer 수정→오케스트레이터 재검증), 순서 4번(검증=오케스트레이터 자체 실행, 읽기·실행만), 서브에이전트 호출(implementer만), 메모(에이전트 목록, 권한 — opencode.jsonc엔 permissions 블록 없음, 각 agent md frontmatter에서 통제), 단계 프롬프트 형식([검증]은 오케스트레이터가 수행).
- `.opencode/agents/orchestrator.md`: 검증 역할·공통 점검 자체 수행 추가, `subagent` 권한 implementer만.
- `.opencode/agents/verifier.md`: **삭제**.
- `.opencode/opencode.jsonc`: 주석 갱신(default_agent만 지정, 에이전트 2개).
- `.opencode/agents/implementer.md`: stale verifier 참조 2곳 수정.
- `CLAUDE.md`는 미변경(Claude Code용).
- 이번 P7g 수정 루프부터 검증은 오케스트레이터가 직접 수행.

## 인계 처리 (2026-11-29, Claude Code 복귀)
- 인계 점검: docs/reviews/takeover-review-1.md
- 사용자 결정: (1) CLAUDE.md 두 줄(D1~D15, D2에 D15·AppActivator) 메인 세션이 고침(48c1488) (2) 단계 브랜치를 쓰지 않고 main으로 합침(wip/p7g-local fast-forward 후 삭제) (3) OpenCode 파일 삭제(0b71151) (4) P7s를 처음부터 다시 — 로컬 LLM의 P7s·P7g 코드를 P7f 통과 시점(5846046)으로 되돌림(bfe201c). 되돌린 커밋 d702d10·54b06be는 기록으로 남아 참고 가능 (5) 태그: P7g-pass·P7s-pass 삭제, P7f-pass를 5846046에
- 위 "P7s"·"P7g" 절(로컬 LLM 기록)은 참고 기록이다. P7g 사용자 확인에서 나온 B1~B5는 P7g를 다시 할 때 반영한다

## P7s 설정 창 구조 정리: 사이드바, 키 상세 동작·LED 탭 (다시)

### 시작 커밋
bfe201c

### 이전 시도에서 가져올 사용자 결정·확인 사항
- 사이드바 "키 배치" 아이콘: `square.grid.4x3`은 이 시스템에 없음 → 사용자 결정 `square.grid.3x2`
- 이전 시도에서 창 최소 폭이 사이드바+내용을 담지 못해 사이드바가 안 보였음(사용자 확인 1번 실패 후 수정)

### 한 일
- 구현: Claude implementer(서브에이전트). 이전 시도(d702d10)는 참고만 하고 코드를 그대로 복사하지 않았다.
- 창 구조: 왼쪽 사이드바(190pt 고정, 키 배치 `square.grid.3x2` / 장치 `keyboard` / 앱 플러그인 `puzzlepiece.extension` / 일반 `gearshape`) + 오른쪽 내용 영역. 사이드바 아래에 장치 연결·입력 차단 줄(`MenuBarStatus`, 메뉴바와 같은 출처)과 권한 없음 경고 + "시스템 설정 열기". 권한 배너는 내용 영역 상단.
- 화면 상태는 순수 값 `SettingsNavigation`(`Clasp/Domain/SettingsNavigation.swift`: 요청한 화면, 마지막 탭, 장치 없으면 장치 화면). `SettingsModel`은 이를 들고 `screen`·`selectScreen`·`selectedTab`·`selectTab`을 제공. 기존 `deviceChooserRequested`·`generalRequested`·`showsDeviceChooser`·`showsGeneral`·`openGeneral`·`closeGeneral`은 없앴다(`openDeviceChooser`/`closeDeviceChooser`는 장치 화면이 쓰므로 유지).
- 키 배치 화면: 제목 + 장치 표시 버튼(누르면 장치 화면), 격자(P7a·P7b 그대로), 우측 키 상세, 하단 저장 영역.
- 키 상세(키 하나): 머리(키 번호·행열·상태·키 이름) + 탭 줄(`KeyDetailTabBar`: 동작 / LED, 동작 미지정이면 동작 탭 옆 주황 점 `KeyEdit.actionUnspecified`) + 탭 내용(스크롤) + 공통("바인딩 삭제"). 동작 탭: 대상 앱, 동작 종류·편집, 실행해 보기(②), 앱 메뉴에서 고르기(①, ActionEditorView 안). LED 탭: 팔레트·HEX·장치에서 미리보기(③).
- 여러 키 선택: 같은 두 탭. 동작 탭에는 대상 앱만, LED 탭에는 색. "선택한 키에 적용"과 Q2 확인은 그대로(적용 버튼은 두 탭 입력을 함께 쓰므로 탭 밖).
- 탭을 바꿔도 draft는 그대로(탭은 화면 표시만 바꿈). 마지막 탭은 모델이 기억해 다른 키·여러 키 선택에도 유지.
- 장치·일반 화면은 로직 그대로 두고 크기만 `maxWidth/maxHeight: .infinity`로 바꿈. 일반 화면의 "키 편집으로 돌아가기" 버튼은 사이드바가 대신하므로 뺐다.
- 창 크기: 최소 폭 = 사이드바 190 + 구분선 1 + (격자 600 + 구분선 1 + 키 상세 최소 380) = 1172, `SettingsView`의 상수 한 곳에서 계산. 사이드바는 고정 폭 + `fixedSize` + `layoutPriority`라 안 밀림. 최소 높이는 모든 화면 공통 `minBodyHeight + 90`(P7a의 contentSize·격자 6행 최소 높이 유지, `.windowResizability(.contentSize)` 그대로).
- 테스트: `ClaspTests/SettingsScreenTests.swift` 새로 작성 9개(순수 상태 5, 모델 4). draft 유지 테스트는 `draft`와 `edit` 값 자체를 사이드바 왕복 전후로 비교하고 키 이름·색 값도 확인.

### 이전 시도에서 가져온 것 / 새로 짠 것
- 가져온 것(아이디어): 사이드바 구성·상태 줄 방식, `square.grid.3x2`, 사이드바 고정 폭 + 내용 영역 최소 폭 방식, 화면 상태를 모델에 둠.
- 새로 짠 것: 화면·탭 상태를 순수 값으로 분리(단위 테스트 가능), 사이드바·탭 줄을 별도 뷰 파일로, 키 상세를 머리/탭/공통으로 재구성, 최소 폭을 상수에서 계산, 아이콘 존재 확인 테스트, 주황 점(Q1), draft를 실제로 비교하는 테스트. 이유: 이전 코드는 기능 단위 분리가 약하고 테스트가 약했으며, 설계 8.2의 주황 점·여러 키 탭 구성이 빠져 있었다.

### 설계와 달라진 점
- clasp-ui의 LED 효과(D14, 3-1절)·앱 열기 동작(D15) 그림은 이번 범위 밖이라 뺐다(LED 탭은 색만, 동작 종류는 키 조합·키 순서·메뉴·동작 없음). 앱 플러그인 화면은 안내 문구만(L4).
- 화면 설계에서 "선택한 키에 적용"은 LED 탭 안에 그려져 있으나, 동작 탭의 대상 앱 입력과 함께 적용되므로 탭 밖 하단에 둠.
- 저장 영역은 화면 설계에선 우측 열 아래, 구현은 기존대로 내용 영역 전체 폭 하단(동작은 같음).
- 장치 화면의 "취소"(canClose일 때)는 키 배치로 돌아가는 기존 동작 그대로.

### 사용자 확인 필요 항목
- 실제 화면에서 사이드바 4항목·하단 상태·키 상세 탭 모양과 배치(clasp-ui 3절과 비교), `square.grid.3x2` 모양
- 최소 크기까지 줄였을 때 모든 요소가 보이는지(내 환경 5120x1440 화면에선 확인), 낮은 화면에서 위·아래 잘림이 없는지
- 사이드바 이동 후 키 배치 복귀 시 저장 안 한 변경이 남아 있는지, 장치 전환·창 닫기·종료 때 저장 질문
- 키 찾기(Q5), ⌘Tab 표시, 미리보기·실행해 보기가 이전과 같은지

### 다음 단계로 넘길 것
- P7g: LED 탭의 효과 UI는 `KeyEditorView.ledTab`·`BulkEditorView`의 `.led` 분기에 추가. P7h: 동작 종류에 앱 열기는 `actionTab`의 동작 종류 선택에 추가. L4: `SettingsView.appPluginsPlaceholder` 교체.

### 검증 결과
- 구현 단계(implementer) 결과: Debug·Release 빌드 성공(Swift 6 경고 없음), 전체 테스트 통과(234 케이스, 실패 0). 실행 확인: 최소 크기(1172x734)에서 사이드바 4항목·하단 상태·저장/취소 버튼이 창 안, 사이드바 4화면 전환·LED 탭 유지 확인, config.json 해시 복원(f835cbfc…) 확인. 메인 세션 검증 전.
- 2026-11-29 P7s-review-3(메인 세션): 통과(f3c9fa4). 차단·주요 없음. 테스트 235개, Release 빌드 성공. 경미 3건(일괄 적용 버튼 위치, 저장 영역 위치, ledTest* 정리는 P7g)
- 2026-11-29 사용자 의견(사용자 확인 1번 관련): 설정 창은 최소화·크기 변경 자체가 안 된다(창 크기가 내용으로 고정, contentSize). 최소화·크기 변경 기능은 만들지 않는다(사용자 결정). 확인 1번은 "열린 창에서 사이드바 4항목·상태 줄·취소/저장이 다 보이는지"로 본다

### 사용자 확인 결과
- 2026-11-29 사용자 확인 1~6 정상(사용자 보고). 1번은 "열린 창에서 모두 보이는지"로 확인
- 사용자가 알린 로그: `It's not legal to call -layoutSubtreeIfNeeded on a view which is already being laid out. … Break on void _NSDetectedLayoutRecursion(void) to debug. This will be logged only once.` → 원인 조사·수정 진행(P7s-review-4)

### P7s 레이아웃 재귀 경고 조사 ("-layoutSubtreeIfNeeded on a view which is already being laid out")
- 재현: 앱 시작 직후(설정 창을 열기 전)에 `_NSDetectedLayoutRecursion` 중단점이 걸린다(lldb). 사이드바·탭 전환과 무관.
- 스택 요약(Clasp 프레임 없음, 전부 시스템): SwiftUI `App.main` → RunLoop → FrontBoardServices `FBSWorkspaceScenesClient createSceneWithIdentity…`(씬 생성) → AppKit 창 `_setFrameCommon:display:` → 뷰 `setFrame:` → frame 변경 알림 옵저버(AppKit 내부) → 창 `_setFrameCommon:display:` → `_layoutViewTree` → `layoutSubtreeIfNeeded` → `_NSDetectedLayoutRecursion`.
- 비교: P7s 이전(bfe201c) 빌드에서도 같은 스택으로 같은 중단점이 걸린다 → P7s 변경과 무관, 이전부터 있던 것.
- 판단: SwiftUI/AppKit 내부의 창 프레임 설정·레이아웃 재진입(씬 생성 시점)이며 Clasp 코드가 호출하는 곳이 없어 코드로 막을 수 없다. 코드 수정 없음. AppKit이 "한 번만 기록, 앞으로 깨질 수 있음"이라고 한 경고이며 동작에는 영향이 없다.
- 2026-11-29 P7s-review-4: 통과(코드 수정 없음). 레이아웃 재귀 경고는 앱 시작 때 AppKit 내부(창 프레임 변경 알림 재진입)에서 나오며 P7s 이전에도 있었다. 태그 P7s-pass를 이 기록 뒤로 옮김. P7s 사용자 확인 완료

## P7g LED 효과 설정 (D14) — Claude·Codex 방식

### 시작 커밋
959aa4e

### [먼저] 확인
- P7s 완료(P7s-pass, 사이드바 + 동작·LED 탭) / 설계 v0.25 / D14 "누르면 반응은 장치 방식" — 모두 확인

### 작업 방식(이 단계부터, CLAUDE.md·AGENTS.md·docs/AGENT_WORKFLOW.md)
- 구현·기술 검증: Codex CLI(`codex exec -s workspace-write`). Codex 빌드는 `CODE_SIGNING_ALLOWED=NO`, `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'`, `-derivedDataPath /tmp/clasp-codex-dd`(사용자 승인)
- 제약: Codex 샌드박스에서는 XCTest 실행 불가(testmanagerd 통신 차단) → 테스트 실행은 Claude가 한다. `.git` 쓰기 불가 → 커밋은 Claude가 사용자 승인 후

### 인수 조건 (구현 전 고정)
- AC1 설정 파일: 바인딩 `ledEffect`를 6.1대로 읽고 쓴다(steady / blink + speed·onMs·offMs / pressFlash + shape·trigger·speed·onMs). 필드 없음 → steady, 모르는 값 → steady + 로그. schemaVersion 1. 기존 config.json(현재 `ledEffect` 10건 포함)이 그대로 열리고 저장 후에도 모르는 필드가 보존된다
- AC2 변환(D14 표): 프리셋 빠르게 25 / 보통 50 / 느리게 100, 직접 입력 ms → /8 반올림 → 1~255 제한. Blink 8·Trigger 0 + [25][26]. 누르면 반응 Light Mode 9/3/15/14 × Trigger 1/3, Blink Once·Breathing Once만 [25]를 쓰고 Fade In·Fade out은 [25]를 바꾸지 않는다. [26]은 누르면 반응에서 바꾸지 않는다. [23] 상위 비트·Color Mode 등 대상 외 바이트는 읽은 값 그대로(F6). 단위 테스트는 사전 확인 문서의 실측 LED 프레임(Captured.led20Response)과 그 대상 바이트만 바꾼 변형으로
- AC3 LEDPolicy: 목표 상태 = (색, 효과·세부 값). ledState와 하나라도 다르면 그 키를 다시 쓴다(효과·세부 값만 바뀌어도). P7f의 임시 "모두 steady" 제거. 끔 = steady + 000000. 재연결 때 효과까지 다시 쓴다(6.4). Save 없음(D4)
- AC4 키 하나 LED 탭: LED 색 아래 효과(켜짐 유지 / 계속 깜박임 / 누르면 반응). 깜박임 → 속도(빠르게/보통/느리게/직접 입력 켜짐·꺼짐 ms). 누르면 반응 → 반응 모양 4, 누를 때 2, 속도(서서히 켜짐·꺼짐에서는 숨김). 기본값은 D14 표(보통, 한 번 깜박, 바로). 효과를 바꿔도 레이아웃이 밀리거나 깨지지 않는다(이전 시도 B2)
- AC5 여러 키 LED 탭: 색과 함께 효과·세부 설정. 서로 다르면 "여러 값". 일괄 범위는 앱·색·효과뿐(D8, D9). 바인딩 없는 키에 앱 없이 효과·색만 넣으면 조용히 무시하지 않고 적용되지 않는다는 안내를 보인다(이전 시도 B4)
- AC6 격자 칸: 효과가 켜짐 유지가 아니면 칸에 작게 표시(화면 설계 9절)
- AC7 미리보기(③): 고른 색 + 효과·세부 설정으로 켜고 P7e 규칙(3초, 겹침, 해제·닫기 취소)대로 목표(색+효과)로 되돌린다
- AC8 draft·저장 흐름(Q4) 그대로. 빌드 경고 없음, 전체 테스트 통과, Release에 개발용 코드 없음(`ledTest*` 상태 변수도 DEBUG로)
- AC9 진단: 실제 쓴 LED 프레임의 [23]~[29]를 led 로그(info)에 남긴다(이전 시도 B1 "누르면 반응이 앱에서 안 됨" 원인 확인용)

### 이전 시도(로컬 LLM, 54b06be)에서 가져올 사용자 확인 결과
- B1 [차단] 누르면 반응(한 번 깜박 등)이 앱에서 동작 안 함, 한 번 숨쉬기는 깜박거림. P7f 진단(효과만 쓰기, [25]=100 보존)과 앱 경로(색+효과, [25]=속도 값)의 차이로 보이나 [미확인] → 사용자 확인 3과 AC9 로그로 확인
- B2 [주요] 효과 선택 시 레이아웃 밀림 → AC4
- B3 계속 깜박임 정상 / B5 미리보기 3초 유지
- B4 [주요] 일괄 효과가 바인딩 없는 키에서 조용히 무시됨 → AC5

### 한 일

- 바인딩 효과 스키마, D14 변환과 색·효과 동기화, 효과 미리보기 및 복귀를 연결했다.
- 단일·일괄 LED 탭에 공용 고정 크기 효과 편집기를 넣었다. 격자 표시, 일괄 “여러 값”, 적용에서 제외되는 키 안내, 실제 LED 전송 바이트 로그를 추가했다. P7f 시험 상태는 DEBUG로 이동했다.

### 설계와 달라진 점

- D14의 장치 바이트 매핑과 P7e의 3초 규칙을 적용했다. 같은 효과 안에서도 세부 설정 전환에 필요한 높이를 미리 확보한다. 일괄 미리보기에서 효과를 고르지 않았으면 미리보기 키의 편집본 효과를 사용한다.

### 사용자 확인 필요 항목

- 단일·일괄 LED 탭 레이아웃과 바인딩 없는 키 안내, 실제 설정 보존과 Q4 흐름을 확인한다.
- 깜박임 속도와 누름 반응 8조합을 관찰한다. 같은 키·색에서 AC9 로그로 저장 후 쓰기와 P7f 진단 쓰기를 비교해 B1 및 [25] 속도 영향을 확인한다.
- 대상 앱 상태·일시 정지·재연결에 따른 효과 복귀와 미리보기 만료·겹침·창 닫기·해제 동작을 확인한다.

### 다음 단계로 넘길 것

- Claude가 전체 XCTest와 독립 인수를 실행한다. 사용자 장치 관찰 후 B1을 판정한다. Release AppIntents 메타데이터 경고 1건이 남아 있다. 상세 근거와 절차는 `docs/reports/P7g-P7g-1.md`에 기록했다.

### 검증 결과
- 2026-11-29 Codex P7g-1: PARTIAL(빌드 PASS, 테스트는 샌드박스 제약으로 Claude 실행). 상세: docs/reports/P7g-P7g-1.md
- 2026-11-29 P7g-review-2(Claude 인수 검증): PENDING_MANUAL_VERIFICATION. 서명 빌드 성공, 테스트 264개 통과, Release 개발용 심볼 0, 실제 config.json으로 실행 시 바인딩 10개 로드·24키 steady 끔·[23]~[29] 로그 확인. 장치·화면 관찰은 사용자 확인

### 사용자 확인 결과
- 2026-11-29 사용자 확인 1·2·4·5·6 정상(사용자 보고). B2(레이아웃)·B4(일괄 안내) 재발 없음
- 3: 결함. "누르면 반응"에서 "누를 때 = 바로(Press Light Up, Trigger 1)"는 잘 안 되고 "서서히(Press Fade In, Trigger 3)"는 잘 됨(Key ID 9, 한 번 깜박, 보통)
  - 증거: 서서히 쓰기 프레임 `[23]~[29]=09 03 32 64 ff 00 a0`(17:32:53 등). 바로 쓰기 프레임은 info 로그가 지워져 남아 있지 않음 → 재현 요청
  - 같은 [25]=0x32에서 Trigger 3은 되므로 속도 값은 원인이 아님. P7f 진단(효과만 쓰기, [25]=100 보존)에서는 Trigger 1 조합도 됐음
- 한 번 깜박·한 번 숨쉬기의 속도가 반응 속도를 바꾸는지(설계 9장 미확인): 사용자 기록 대기
- 2026-11-29 3번 결함 재현(사용자 + 메인 세션 로그). Key 9, Light Mode 9(한 번 깜박), [25]=0x32:
  - 앱 "바로" `[23]~[29]=09 01 32 64 ff 00 a0`(Trigger 1): LED가 아예 켜지지 않음(9회 누름)
  - 앱 "서서히" `09 03 32 64 ff 00 a0`(Trigger 3): 꺼진 상태에서 누르면 서서히 켜지고, 켜진 상태에서 누르면 꺼졌다가 서서히 켜짐. 쓴 직후는 꺼진 채 시작(설계 "평소 켜짐"과 다름)
  - 개발 메뉴 효과 시험 `09 00 64 64 00 ff 00`, `09 00 62 64 00 ff 00`(Trigger 0): 사용자 보고 "됨"(모양 확인 대기)
  - 판단: Clasp는 설계 D14 표대로 쓰고 있다. D14의 "누를 때 바로 = Press Light Up(1)" 대응이 이 장치 관찰과 맞지 않고, P7f 기록("Trigger 1·3 8개 조합 모두 평소 켜짐 → 반응 → 다시 켜짐")과도 어긋난다(P7f 관문 결과 표가 비어 있어 당시 값 확인 불가) → 설계 결정 필요(Chat), 코드 수정 보류
  - 추가 관찰(사용자): 개발 메뉴 Trigger 0(Light Mode 9)은 누름 반응 없이 계속 켜져 있음
  - Light Mode 9 정리: T0 = 계속 켜짐·반응 없음 / T1 = 켜지지 않음 / T3 = 쓴 직후 꺼짐, 누르면 서서히 켜지고 이후 켜진 상태에서 누르면 꺼졌다 서서히 켜짐. 설계 기대(평소 켜짐 → 반응 → 다시 켜짐)를 그대로 만족하는 Trigger는 없음 → D14 "누를 때" 재결정 필요(Chat)
  - 추가 시험(사용자, SayoDevice 웹 도구, Key 9, Light Mode 9 Blink Once):
    - A Trigger 2 (Release Light Up): 설정 직후 켜짐, 누르거나 뗄 때 반응 없음
    - B Trigger 4 (Release Fade In): 설정 직후 켜짐(작동), 누르면 한 번 깜박인 뒤 꺼짐
  - Light Mode 9 종합: T0 계속 켜짐·반응 없음 / T1 켜지지 않음 / T2 계속 켜짐·반응 없음 / T3 처음 꺼짐 → 누르면 서서히 켜짐, 켜진 상태에서 누르면 꺼졌다 서서히 켜짐 / T4 처음 켜짐 → 누르면 한 번 깜박이고 꺼짐. 설계 기대(평소 켜짐 → 반응 → 다시 켜짐)를 그대로 만족하는 Trigger는 여전히 없음
    - B 보충: T4에서 꺼진 상태로 누르면 켜졌다가 서서히 꺼짐. 즉 T4는 매번 반응 후 꺼진 채로 남음
  - 사용자 결정(2026-11-29): "누를 때" 선택지는 일단 유지
  - 사용자 결정(2026-11-29): "바로"를 Trigger 1 → 4(Release Fade In)로 바꾼다. "서서히"는 Trigger 3 유지. 설계 D14 표를 Chat에서 고친 뒤 Codex에 수정 위임 (대기)

### P7g-2 수정 (설계 v0.26, a454a07) — 인수 조건 (고정)
- AC-F1: pressFlash `trigger: "pressLightUp"`(바로) → [24]=4, `"pressFadeIn"`(서서히) → [24]=3. Light Mode([23] 하위)·[23] 상위·[25]·[26] 처리는 v0.25와 같음
- AC-F2: 설정 파일 `trigger` 이름은 바뀌지 않음. 기존 설정 파일을 그대로 읽고 다시 저장해도 같은 이름으로 씀
- AC-F3: 화면의 "누르면 반응"·"누를 때" 설명이 D14 v0.26 "누를 때" 표의 동작과 맞고, "평소 켜짐 → 반응 → 다시 켜짐"이라고 말하지 않음
- AC-F4: 효과→장치 값 테스트가 v0.26 표를 확인함. 그 밖의 테스트 검증 조건은 바뀌지 않음. 전체 테스트 통과, Swift 경고 없음
- AC-F5: 범위 밖 변경 없음 (P7f 개발 메뉴 후보 시험은 그대로)
- 사용자 확인: Key 9 한 번 깜박 + 바로 → 로그 [24]=04, 처음 켜짐 → 누르면 한 번 깜박 후 꺼짐 → 다시 누르면 켜졌다 서서히 꺼짐. 서서히는 이전과 같음
- P7g-2 사용자 확인(2026-11-29, Key 9 한 번 깜박): 서서히 = 누르면 점점 켜짐 / 바로 = 누르면 점점 꺼짐. 설계 v0.26 "누를 때" 표와 같은 방향. 로그 [24] 값, 화면(문구·밀림), 속도 영향은 답 대기
  - 바로 보충: 처음 켜짐 → 누르면 점점 꺼짐 → 꺼진 상태에서 누르면 완전히 켜진 뒤 서서히 꺼짐. 설계 표·화면 문구의 첫 누름 "한 번 깜박이고 꺼짐"과 표현이 다름(웹 도구 시험 B에서는 "한 번 깜박인 후 꺼짐"으로 관찰) → 문구 조정 여부 사용자 결정
  - 사용자 결정·확인(2026-11-29): "바로" 문구를 실제 동작대로 고침(설계 D14 표·F17, ui.html — 메인 세션 수정, 화면 문구는 Codex P7g-3). 화면(문구·밀림) 확인함, 속도 변경 확인함. 로그 [24] 바이트 확인은 사용자가 생략(NOT_VERIFIED, 자동 테스트로 [24]=4/3 확인)
- P7g 검증 결과: PASS (docs/reviews/P7g-review-3.md). 테스트 264 통과. 예외: P7g-2 로그 바이트 관찰은 사용자 승인으로 생략. `P7g-pass` 태그 이동은 사용자 승인 대기

## P7h 앱 열기 동작 (D15) — Claude·Codex 방식
- 시작 커밋: 9312629
- 근거: P7e ②는 `NSApp.yieldActivation(to:)` + `NSRunningApplication.activate()`로 대상 앱을 앞으로 가져왔고 사용자 확인 1~3 통과 → 이 방식으로 시작. 키 누름(설정 창 닫힘, Clasp가 앞에 없음)에서 되는지는 따로 확인

### 인수 조건 (고정)
- AC1 AppActivator(Domain): 활성화(숨김·최소화 해제 포함) + 최전면 확인(시간 제한 상수). 앱 미실행이면 Bundle ID로 설치 위치를 찾아 실행 후 앞으로. 결과 = 실행함 / 앞으로 가져옴 / 이미 앞에 있음 / 실패(설치 안 됨, 실행 오류, 시간 안에 최전면 안 됨). 같은 Bundle ID 여럿이면 가장 최근에 앞에 있던 인스턴스. 첫 방식이 최전면을 못 만들면 다른 방식(NSWorkspace 열기 요청 ↔ 직접 활성화)을 시도할 수 있고, 어느 방식이 최전면을 만들었는지 action 로그에 남김
- AC2 대상 앱을 앞으로 가져오는 코드는 AppActivator 안에만 있음. ② 실행해 보기도 AppActivator를 쓰고 결과는 이전과 같음
- AC3 BindingStore: action type `activateApp`(파라미터 없음) 읽기·쓰기. 기존 설정 파일은 그대로 읽힘
- AC4 activateApp만 D2의 "앱 실행 안 됨"·"앱이 앞에 없음" 판정을 건너뜀. 다른 동작의 D2 규칙은 그대로. 일시 정지(Q3)·설정 창 열림(Q5)에서는 실행 안 함. 손쉬운 사용 권한 없어도 실행(7장 예외)
- AC5 키 누름 표시: "실행됨" + 실행함/앞으로 가져옴/이미 앞에 있음, 실패는 "실행 실패 · 이유". 막 실행해 창이 없으면 마우스가 있는 화면(Q6). 표시 패널이 포커스를 가져가지 않음
- AC6 설정 창: 동작 종류 "앱 열기", 편집 영역은 설명만(화면 8절), 격자 칸 이름 "앱 열기", ②는 앱 열기면 대상 앱 미실행이어도 활성. 종류 전환 시 파라미터 처리는 기존 종류 전환과 같음
- AC7 순수 판정·변환은 단위 테스트. 전체 테스트 통과, Swift 6 경고 없음, 범위 밖 변경 없음, 메인 스레드 밖 UI 접근 없음

### P7h 사용자 확인 (2026-11-29)
- 1~7 모두 정상(사용자). 활성화 방식 로그 값은 받지 않음(NOT_VERIFIED, 사용자 기록 대기)
- 판정: PASS (docs/reviews/P7h-review-1.md 경미 2건 기록 유지)
- 사용자 제안: 앱 열기 키는 대상 앱이 꺼져 있어도 LED 설정(예: 켜짐 유지)대로 켜야 하지 않나? → 현재 구현은 설계 D15 "LED는 R3 그대로(앱 실행 중이면 켬)"·6.3과 같음. 설계 변경 사항이라 Chat 결정 대기
- 사용자 재확인(2026-11-29): 7(② 실행해 보기) 정상. 활성화 방식 로그 값은 받지 않음. 앱 열기 키 LED 변경은 사용자가 Chat에서 설계를 바꾼 뒤 전달 예정(대기)

## P7h-2 앱 열기 키 LED (설계 v0.27) — Claude·Codex 방식
- 시작 커밋: (아래 커밋 직전) 설계 v0.27 커밋 위. "바로" 문구는 사용자 승인으로 1e8930f 내용 유지
### 인수 조건 (고정)
- AC-L1 LEDPolicy: 동작이 앱 열기인 키는 대상 앱 실행 여부와 관계없이 바인딩 색 + 켜짐 유지로 켠다. 끄는 경우는 다른 키와 같다(일시 정지 Q3, Clasp 종료 D6, 앱 미설치 7장, 바인딩·동작 없음)
- AC-L2 앱 실행·종료 때 앱 열기 키 LED는 바뀌지 않는다(6.4). 재연결 시 목표 상태 복귀는 기존과 같다
- AC-L3 앱 열기일 때 저장된 `ledEffect`는 읽지 않고 켜짐 유지로 쓴다. 저장 값은 지우지 않아 다른 동작으로 바꾸면 다시 쓰인다
- AC-L4 설정 창: 앱 열기 키의 LED 탭은 효과 선택 비활성 + "앱 열기 키는 항상 켜짐 유지" 표시. 여러 키 일괄 지정의 효과는 앱 열기 키에 적용하지 않음(색은 적용). 격자·시안 표시는 화면 설계 v0.27과 같게
- AC-L5 다른 동작 종류 키의 LED 규칙(R3, 6.3, D14)은 그대로. 순수 판정은 단위 테스트, 전체 테스트 통과, Swift 경고 없음, 범위 밖 변경 없음
### P7h-2 사용자 확인 (2026-11-29)
- 1~5 모두 정상(사용자). 판정: PASS (docs/reviews/P7h-review-2.md)

## L1 Lightroom 플러그인 뼈대 (D7-a, D12) — Claude·Codex 방식
- 시작 커밋: a8513c5
### 인수 조건 (고정)
- AC1 plugins/lightroom/ClaspLR.lrplugin/Info.lua: 이름, 식별자, 버전
- AC2 Library › Plug-in Extras 메뉴에 "크롭 4:5" 항목. 실행 시 로그만 남김(크롭 동작 없음)
- AC3 사용한 SDK API·Info.lua 키는 모두 docs/reference/lr-sdk/ 문서에 있음(문서 위치를 보고서에 표로). 문서에서 확인 못 한 API는 쓰지 않고 보고
- AC4 버전 필드는 L4 PluginManager가 기계적으로 읽을 수 있는 형식이고, 형식을 progress.md L1 절에 적음
- AC5 docs/gates/L1-result.md 양식: 수동 설치 방법(Modules 폴더 복사), 메뉴 항목 표시 여부, Plug-in Manager에서 처음부터 켜져 있는지(D12 미확인), Lightroom 메뉴 언어
- AC6 범위 밖 변경 없음(앱 소스·설계 문서 변경 없음)
### L1 결과 (Codex L1-1)
- 한 일: plugins/lightroom/ClaspLR.lrplugin (Info.lua, CropFourByFive.lua — 실행 시 LrLogger trace 로그만), docs/gates/L1-result.md 양식
- 식별자 `net.ceinfactory.app.Clasp.lightroom`, 이름 `ClaspLR`, LrSdkVersion 16.0 / LrSdkMinimumVersion 3.0, 메뉴 LrLibraryMenuItems(Library › Plug-in Extras) "크롭 4:5"
- **버전 형식 (L4 PluginManager가 읽음)**: Info.lua(UTF-8)의 최상위에 한 줄 `VERSION = { major = 0, minor = 1, revision = 0 },`. 세 값은 선행 0 없는 10진 비음수 정수, 순서 고정. 읽는 법: 행 단위로 `^[ \t]*VERSION[ \t]*=[ \t]*\{[ \t]*major[ \t]*=[ \t]*(0|[1-9][0-9]*)[ \t]*,[ \t]*minor[ \t]*=[ \t]*(0|[1-9][0-9]*)[ \t]*,[ \t]*revision[ \t]*=[ \t]*(0|[1-9][0-9]*)[ \t]*\}[ \t]*,[ \t]*$`에 맞는 행이 정확히 하나여야 하고, (major, minor, revision) 순으로 비교. 없음·중복·형식 불일치는 "버전 읽을 수 없음". Lua 실행 불필요
- SDK 근거: 매니페스트 키는 SDK Guide PDF pp.22–25·34–35, LrLogger는 API Reference modules/LrLogger.html (docs/reports/L1-L1-1.md 표). 문서에 없는 API 사용 없음
- 검증: SDK luac 실행 불가(SIGKILL) → NOT_VERIFIED. 대체로 Lua 5.1 호환 LuaJIT 구문 검사·메뉴 스크립트 호출 시험 통과(Codex)
- L1 사용자 확인(2026-11-29): Plug-in Manager에 정상 로드·처음부터 켜짐(D12 미확인 → 확인), 메뉴 한국어, "크롭 4:5" 보임, 실행 시 로그 한 줄·사진 변화 없음(의도대로). 판정 PASS. 미기록: Lightroom 버전, 실제 로그 파일 경로, 한국어 메뉴 경로 문자열
- L1 보충(사용자): Lightroom Classic 16.0.1. 로그는 ~/Library/Logs/Adobe/Lightroom/LrClassicLogs 안. 한국어 메뉴 경로 `라이브러리 › 플러그인 추가 기능 › 크롭 4:5`, 그 위에 선택 불가 머리글 `ClaspLR`. Clasp 메뉴 동작(5.3)으로 부를 때 이 경로를 쓰고, 머리글이 AX 메뉴 트리에서 어떻게 보이는지는 [미확인]

## L2 크롭 4:5 동작 — Claude·Codex 방식
- 시작 커밋: 9a432e0
### 인수 조건 (고정)
- AC1 "크롭 4:5" 실행 시 현재 사진의 크롭 도구를 열고, 사진 크기로 4:5 영역(사진 방향에 맞춰: 가로 사진은 5:4, 세로 사진은 4:5 — 방향 해석은 사전조사 문서 기준, 가운데 정렬)을 계산해 크롭 값을 설정한다. 크롭을 확정하지 않는다
- AC2 카탈로그·현상 API 호출은 SDK 문서가 요구하는 비동기 작업(task) 안에서. 쓴 API는 모두 docs/reference/lr-sdk/ 문서에 있고 위치를 보고서 표에 적는다. 문서에 없는 API는 쓰지 않고 보고
- AC3 기울기 보정된 사진, 선택된 사진 없음, Develop 모듈이 아닐 때의 처리를 SDK 문서 범위에서 정하고 보고서·progress.md에 적는다
- AC4 4:5 영역 계산은 순수 함수로 분리하고 가로·세로·정사각형 입력으로 검증(가운데 정렬, 비율 오차)
- AC5 docs/gates/L3-result.md 양식: 비율 잠금 유지 여부(사전조사의 버그), 기울기 보정 사진, 가로·세로 사진 결과
- AC6 범위 밖 변경 없음(앱 소스·설계 문서 변경 없음). 버전 필드는 L1 형식 유지(필요하면 올림)
- L2-1 결과(Codex): PARTIAL. 계산(가로 5:4, 세로·정사각형 4:5, 가운데, 최대 크기)·Develop 전환·크롭 도구 열기·예외 분기·L3 양식은 됨. 크롭 경계 쓰기가 SDK 문서에 없어 보류(문서: setValue 허용 param에 Crop 경계 없음, CropLeft 등은 getDevelopSettings 읽기 필드)
- 사용자 결정(2026-11-29): 문서 밖 쓰기 두 방식을 예외로 허용하고 둘 다 구현해 개발용 메뉴 항목 둘로 Lightroom에서 비교한 뒤 하나를 남긴다. A = LrDevelopController.setValue("CropLeft"/"CropTop"/"CropRight"/"CropBottom"), B = photo:applyDevelopSettings{CropLeft…}. 예외 사용은 보고서에 기록
- AC1 보충: 비교 기간에는 "크롭 4:5"(기본 = A) 외에 시험 항목 "크롭 4:5 [A setValue]", "크롭 4:5 [B applyDevelopSettings]"를 둔다. 비교 후 하나만 남기는 정리는 L2 사용자 확인 뒤 따로 한다
- L2-2 결과(Codex, 0.2.1): 메뉴 "크롭 4:5"(=A), "크롭 4:5 [A setValue]", "크롭 4:5 [B applyDevelopSettings]". 예외 쓰기는 CropFourByFiveTask.lua 두 곳뿐(A setValue Crop 경계, B applyDevelopSettings)
- 예외 상황 처리(AC3): 선택 없음·동영상·원본 크기 이상 → 건너뜀(로그만). 기울기(CropAngle ≠ 0, 또는 읽기 실패) → 건너뜀(로그만). Develop 모듈이 아니면 Develop으로 전환을 요청하고 대상이 그대로인지 확인한 뒤 진행. 여러 장 선택이면 활성 사진 한 장만. 쓰기 전후 경계를 getDevelopSettings로 읽어 로그
- Claude 독립 실행: Codex QA 스크립트(LuaJIT 구문 검사 + 순수 계산 + 모의 SDK) 46 PASS / 0 FAIL
- L2 사용자 확인 중 결함(2026-11-29): Clasp 키(메뉴 동작 `라이브러리 › 플러그인 추가 기능 › 크롭 4:5`) 실행 실패. action 로그 "결과=실패 - 메뉴 항목 없음 (3번째 단계)". 원인: Lightroom이 플러그인 머리글(`ClaspLR`) 아래 항목 제목 앞뒤에 공백을 붙임 → 앱 메뉴에서 고르기에서도 "제목 앞뒤 공백"으로 회색(P7e 규칙), 정확 일치 실패. 메뉴에서 직접 실행하면 플러그인은 동작(현상 전환 + 크롭 실행). 앱 메뉴 읽기가 라이브러리를 못 본 것은 Lightroom이 뒤에 있을 때 읽어서(앞에 있었음=false, F15)
- 플러그인 쪽에서는 Lightroom의 들여쓰기를 바꿀 수 없음(SDK에 해당 설정 없음) → 앱의 메뉴 제목 비교 규칙(설계 5.3, P7e ①) 결정 필요. 사용자 결정 대기
- 사용자 결정(2026-11-29): 안 A — 메뉴 제목은 앞뒤 공백을 잘라 비교, 저장 경로는 공백 뺀 제목. 설계 5.3에 한 문장 추가(메인 세션, 기존 설계에 공백 규칙이 없어 추가만 함)
### L2-3 메뉴 제목 공백 무시 (앱) — 인수 조건 (고정)
- AC-M1 메뉴 동작 실행(MenuPathResolver 등): 각 단계 제목을 앞뒤 공백(공백·탭·줄바꿈 등 whitespace) 잘라 비교. 한 단계에 같은 제목이 여럿이면 첫째(기존 규칙)
- AC-M2 앱 메뉴에서 고르기: 앞뒤 공백 때문에 회색이던 항목을 고를 수 있고, 저장 경로는 공백 뺀 제목. 공백을 뺀 제목이 같은 단계에서 둘째 이후인 항목은 기존처럼 회색. P7e 보장 테스트(고를 수 있는 모든 경로를 resolver가 찾음) 유지
- AC-M3 직접 입력 경로도 같은 규칙으로 실행됨. 기존 저장 경로(공백 없는)는 그대로 동작. 설정 파일 형식 변경 없음
- AC-M4 공백 제목 케이스 단위 테스트 추가(가짜 메뉴 트리, 실측 Lightroom 제목 문자열은 지어내지 않고 일반 공백 케이스로). 전체 테스트 통과, Swift 경고 없음, 범위 밖 변경 없음
- L2 사용자 확인(2026-11-29, L2-3 후): 세로 사진에서는 4:5가 잡히지 않는 듯함. 가로 사진은 문제없음(사용자). 현상 모듈에서는 Clasp 키 동작 안 됨 — `라이브러리` 메뉴가 라이브러리 모듈에만 있음. 사용자는 주로 현상 모듈에서 작업 → 메뉴 위치 변경 필요(결정 대기). 세로 원인은 플러그인 로그 확인 필요([미확인]: dimensions가 회전 전 크기일 가능성)
- 플러그인 로그 분석(ClaspLR.log, 2026-11-29, A setValue만 실행됨):
  - 가로 9504×6336: 계산 left 0.0833 / right 0.9167(5:4, 가운데) 맞음. 첫 실행은 After write가 0/0/1/1 그대로였고 다음 실행의 Before write에 쓴 값이 보임 → 쓰기는 반영되나 같은 작업 안의 getDevelopSettings 읽기는 늦게 갱신됨
  - 세로 6336×9504: 계산 top 0.0833 / bottom 0.9167(4:5, 가운데) 맞음. 기존 크롭(0.0724, 0.0427, 0.9870, 0.9573)이 있던 사진이고, 세 번 실행해도 Before가 그 값 그대로 → 쓰기가 반영되지 않음. 원인 [미확인] (후보: 기존 크롭·비율 잠금 상태에서 setValue 무시)
- 사용자 결정(2026-11-30): ① 플러그인 메뉴를 `파일 › 플러그인 추가 기능`(LrExportMenuItems)으로 옮기고 라이브러리 메뉴 항목은 없앤다(단계 프롬프트의 Library › Plug-in Extras에서 변경, 사용자 승인). ② 이미 크롭된 사진이 더 많으므로 기존 크롭 여부와 관계없이 4:5가 잡혀야 한다(AC1 보충)
### L2-4 인수 조건 (고정, 추가)
- AC-P1 메뉴는 파일 › 플러그인 추가 기능에만: "크롭 4:5"(기본) + 비교용 시험 항목. 라이브러리 메뉴(LrLibraryMenuItems) 항목 없음
- AC-P2 기존 크롭이 있는 사진에서도 계산한 4:5 경계가 실제로 반영되도록 쓰기 방식을 시험 항목으로 비교할 수 있게 한다: A setValue, B applyDevelopSettings, (SDK 문서에 있으면) C 크롭 초기화 후 A. 초기화 API가 문서에 없으면 C는 만들지 않고 보고
- AC-P3 쓰기 후 읽기가 늦게 갱신되므로, 쓰기 직후와 짧은 대기(문서화된 API) 후에 다시 읽어 로그에 남긴다
- AC-P4 기존 순수 계산·모의 시험 유지, 범위는 plugins/lightroom/·docs/gates/L3-result.md·보고서
- 로그 추가 근거(2026-11-30 19:32, 사용자가 B 실행): 기존 크롭 세로 사진에서 B applyDevelopSettings는 After write = 0 / 0.083333 / 1 / 0.916667 → 4:5 반영됨. 같은 사진에서 A는 반영 안 됨(이전 기록)
- L2-4 결과(Codex, 0.2.2): 파일 › 플러그인 추가 기능에 "크롭 4:5"(=A) + [A setValue] / [B applyDevelopSettings] / [C 초기화 후 A](LrDevelopController.resetCrop, API Reference 문서에 있음). 라이브러리 메뉴 항목 제거. 쓰기 전·직후·0.25초 후 읽기 로그. Claude 재실행 QA 60 PASS / 0 FAIL
- 사용자 결정(2026-11-30): 원본 전체 기준 계산은 원하는 동작이 아님 → **지금 잡혀 있는 크롭 영역 안에 들어가는 가장 큰 4:5를 기존 크롭의 가운데에** 둔다. 크롭이 없으면 사진 전체 기준. 쓰기는 B(applyDevelopSettings, 기존 크롭 사진에서 반영 확인됨)
### L2-5 인수 조건 (고정, AC1 대체)
- AC-R1 기준 영역 = 현재 CropLeft/Top/Right/Bottom(정규화)을 원본 픽셀로 환산한 사각형. 크롭 없음(0,0,1,1)이면 사진 전체
- AC-R2 비율 방향은 기준 영역 기준: 가로가 긴 영역 → 5:4, 세로가 길거나 정사각형 → 4:5. 기준 영역 안 최대 크기, 기준 영역 가운데. 결과는 다시 정규화해 씀
- AC-R3 기본 "크롭 4:5" = B 쓰기. 시험 항목 [A]/[C]는 사용자 확인 뒤 정리(이번엔 유지, 같은 계산 사용)
- AC-R4 기울기(CropAngle ≠ 0) 건너뛰기 등 기존 예외 처리 유지. 순수 계산 테스트에 기존 크롭 케이스(가로·세로·가장자리 붙은 크롭) 추가. 이미 4:5인 크롭에 다시 실행하면 같은 값
- L2-5 결과(Codex, 0.2.3): 기존 크롭 영역 기준 4:5, 기본 "크롭 4:5" = B. Claude 재실행 QA 76 PASS / 0 FAIL. 예: 로그의 세로 사진(6336×9504, 크롭 0.0724/0.0427/0.9870/0.9573) → 좌우 그대로, 위 ≈0.119 · 아래 ≈0.881 예상
- L2-5 사용자 확인(2026-11-30): 크롭 없는 사진도 4:5가 아니라 16:9처럼 잡힘. 로그(19:54, B): 입력 6336×9504(세로), 쓴 경계 0 / 0.0833 / 1 / 0.9167, 쓰기 반영됨
- 원인 분석(Claude): 쓴 경계를 세로 사진 좌표로 읽으면 4:5(6336×7920)지만, 회전 전 센서 좌표(9504×6336)로 적용되면 9504×5280 = 1.8:1 ≈ 16:9 — 사용자가 본 결과와 일치. 즉 `getRawMetadata("dimensions")`는 표시 방향 크기인데 Crop 경계는 회전 전(카메라 원본) 좌표계로 보임 [추정, 실기 근거 1건]. 앞선 가로 사진(9504×6336)은 회전이 없어 맞았던 것으로 보임
- SDK 문서 확인: getDevelopSettings에 `orientation`(string) 필드가 있음, 값의 의미는 문서에 없음. getRawMetadata에 `croppedDimensions`(크롭 후 크기) 있음
### L2-6 인수 조건 (고정, 추가)
- AC-O1 Crop 경계를 쓰기 전에 사진이 90°/270° 회전 상태인지 판단하고, 그렇다면 기준 영역·계산을 회전 전 좌표계(가로·세로 픽셀 교환)에서 한다. 가운데 정렬은 좌표계 변환과 무관하므로 축 교환만으로 충분한지 보고서에 근거를 적는다
- AC-O2 판단 근거는 SDK 문서에 있는 필드(getDevelopSettings `orientation`, getRawMetadata `dimensions`·`croppedDimensions` 등)만. `orientation` 값의 의미는 문서에 없으므로 원값을 로그에 남기고, 값→회전 대응은 [미확인] 가정으로 표시
- AC-O3 쓰기 뒤 `croppedDimensions`를 읽어 실제 비율이 4:5(가로면 5:4)인지 로그에 "검증=일치/불일치"로 남긴다
- AC-O4 계산 테스트에 회전 케이스 추가(사용자 로그 숫자 6336×9504, 회전 → 경계 left/right 쪽이 잘림). 기존 테스트 유지
- L2-6 결과(Codex, 0.2.4): 축 교환 판단 = ① 기존 크롭이 있으면 croppedDimensions와 경계×dimensions 픽셀 대조 ② 판별 불가(크롭 없음 등)면 orientation 코드 [미확인] 가정(AD/BC/CB/DA = 축 교환, AB/BA/CD/DC = 유지). 원값·근거 로그, 쓰기 후 croppedDimensions로 검증=일치/불일치 로그. Claude 재실행 QA 87 PASS / 0 FAIL
- L2-6 사용자 확인(2026-11-30): 맞게 나옴. 로그 근거: 크롭 없는 회전 세로 사진 orientation="DA" → 축 교환, croppedDimensions 6336×7920(4:5) 검증=일치 / 가로 orientation="AB" → 유지, 7920×6336(5:4) 일치 / 크롭 있는 사진 croppedDimensions 대조로 판별, 2730×3412(4:5) 일치. orientation 대응 가정 중 "AB"=유지, "DA"=교환은 실기로 확인됨(나머지 코드는 [미확인])
### L2-7 정리 — 인수 조건 (고정)
- AC-C1 시험 항목 [A setValue], [B applyDevelopSettings], [C 초기화 후 A]와 A·C 쓰기 코드 제거. 메뉴는 `파일 › 플러그인 추가 기능 › 크롭 4:5`(B) 하나. 승인 예외는 B 한 곳만 남음
- AC-C2 계산·축 판별·검증 로그·예외 처리 동작은 그대로. 진단 로그는 유지(문제 추적용)
- AC-C3 테스트·L3 양식에서 A/C 항목 정리. 버전 올림
- L2 사용자 확인(2026-11-30, 0.2.5): 1~4 확인(파일 메뉴 하나, 현상 모듈 키 실행, 확정 전 크롭 도구·Esc 복원, 비율 잠금 유지). 실행 취소는 크롭 4:5 전의 이전 크롭으로 돌아감(의도대로). 판정 PASS. 실기 미기록: 정사각형·가장자리·이미 4:5 재실행·기울기·선택 없음(단위 시험 통과), orientation "AB"/"DA" 외 코드

## L3 관문: 크롭 4:5 실사용 확인 — Claude·Codex 방식
- 시작 커밋: b611d0d
### 인수 조건 (고정)
- AC1 docs/gates/L3-result.md를 사용자가 순서대로 따라 할 수 있게 정리: L2에서 이미 확인된 칸은 결과 유지, 남은 칸(비율 잠금 유지, 기울기 보정 사진, 가로·세로, 정사각형·가장자리·이미 4:5, 선택 없음, Undo 이름)을 절차와 함께. 결과 칸은 비워 둠. 마지막에 D7-a 전환 판단 칸(Chat 결정)
- AC2 필요하면 진단 로그만 추가: 설정된 크롭 값은 이미 있음. 비율 잠금 상태 등은 SDK 문서에 읽을 수 있는 필드가 있을 때만 로그. 없으면 추가하지 않고 보고
- AC3 진단 추가 외 기능 변경 없음(계산·쓰기·메뉴·예외 처리 동일). 기존 QA 통과
- L3-1 결과(Codex): L3-result.md를 절차(준비·방향/회전/기존 크롭·비율 잠금·기울기/선택 없음·확정 전/Esc/Undo) + L2 기록/L3 결과 두 칸 표 + D7-a 판단 칸으로 정리. 비율 잠금을 읽을 문서화된 필드가 SDK에 없어 진단 로그 추가 안 함(플러그인 파일 dabc938과 바이트 동일, 0.2.5 그대로, Claude git status 확인). 관문: 사용자 기록 대기
- L3 사용자 확인(2026-11-30): 1 비율 유지됨 / 2 기울기 보정 사진은 크롭 도구가 안 나옴(설계한 건너뛰기, 로그 angle=6.81), 그 외 의도대로 / 3 L3-result.md는 사용자 요청으로 Claude가 채움. 관문: 통과(제한 1건: 기울기 보정 사진 미지원). D7-a 판단은 Chat 결정 대기
- 사용자 결정(2026-11-30, D7-a): 2번 — 기울기 보정 사진도 플러그인에서 각도를 계산에 넣어 시도(L3-2). 결과에 따라 D7-a 다시 판단
- 사용자 보고 결함(2026-11-30, 앱): Clasp 실행 중 일반 키보드로 빠르게 입력하면 글자가 씹힘. input 로그(info)에는 키패드 리포트만 있고 차단 판단 기록 없음 → 재현 조건 확인 후 Codex 분석
### K1 키 입력 씹힘 (앱 결함) — 인수 조건 (고정)
- AC-K1 Clasp 실행 중 일반 키보드 이벤트가 이벤트 탭에서 지연·누락되는 경로를 코드에서 찾아 보고(탭 콜백 안 동기 작업·메인 스레드 대기, 탭 타임아웃 비활성화와 재활성화, 키패드 판별 오판으로 일반 키 차단, 이벤트 서비스 ID 비교 실패 등). 근거 없는 추측 수정 금지
- AC-K2 원인이 확인되면 고친다. 키패드 키 차단(D1)과 동작 실행은 그대로. 일반 키보드 이벤트는 차단하지 않고 콜백은 지연 없이 반환
- AC-K3 진단: 탭이 일반 키보드 이벤트를 차단했을 때, 탭 비활성화(타임아웃·사용자 입력) 발생·재활성화 때 input 로그(error/notice, .public)를 남겨 사용자 재현으로 원인을 볼 수 있게
- AC-K4 비공개 API는 EventSuppressor 안에서만(기존 규칙). 전체 테스트 통과, Swift 경고 없음, 범위 밖 변경 없음
- K1-1 결과(Codex, PARTIAL): 원인 미특정. 후보: 활성 이벤트 탭이 메인 런루프에서 돌고, 같은 메인 런루프에서 HID 연결·서비스 갱신(I/O Registry 동기 열거)·HIDChannel.send(메인 액터) 등이 처리되어 탭 콜백이 늦어질 수 있음. 진단 로그 추가(EventSuppressor: 차단 판정, 탭 비활성화 사유·재활성화 결과, Debug 상세 eventAgeMs·callbackWorkNs). Claude 테스트 279 통과, 경고 0. 사용자 재현 로그 대기
### L3-2 기울기 보정 사진 지원 시도 — 인수 조건 (고정)
- AC-S1 CropAngle ≠ 0인 사진도 건너뛰지 않고 4:5(기준 영역 방향 규칙 동일)를 기존 크롭 가운데에 잡는다. 각도에 따른 경계 해석은 SDK 문서에 없으므로 [미확인] 가정 모델을 쓰고 보고서에 근거·가정을 적는다
- AC-S2 쓰기 뒤 croppedDimensions(문서화된 읽기)로 비율을 검증하고, 불일치면 제한 횟수 안에서 보정 쓰기를 반복할 수 있다(반복 횟수·오차 상수, 각 회차 로그). 끝내 불일치면 마지막 상태와 "검증=불일치"를 로그로 남기고 원래 크롭으로 되돌릴지 여부를 보고서에 명시(되돌림은 같은 B 쓰기로)
- AC-S3 각도 0 사진의 동작·결과는 그대로(기존 테스트 유지). 기울기 각도와 결과 경계가 Lightroom 허용 범위(0~1, 사진 안)인지 검사
- AC-S4 진단 로그: 각도, 가정 모델, 회차별 쓴 경계·croppedDimensions·판정
- L3-2 결과(Codex, 0.2.6): 기울기(CropAngle ≠ 0) 사진도 가정 모델(회전 좌표계, ±45° 범위 [미확인])로 기존 크롭 가운데 4:5 계산, croppedDimensions 검증 후 최대 3회 보정 쓰기, 끝내 불일치면 마지막 크롭 유지(자동 원복 없음). CropAngle은 비교 읽기만(쓰기 없음, Claude 확인). Claude 재실행 QA 74 PASS / 0 FAIL
- K1: 사용자 결정(2026-11-30) 재현 확인은 건너뜀(Skip). 진단 로그는 남겨 둠. 결함은 미해결로 열어 둠
- L3-2 사용자 확인(2026-11-30, 0.2.6): 기울인 세로·가로 사진 모두 4:5 아님. 로그: 3회 보정 모두 검증=불일치(예: 3311×4847 → 2877×4110 → 2560×3571), 기울기 있는 사진의 Before 경계가 top > bottom(예: top=0.6 bottom=0.4)
- Claude 로그 분석(모델 확인): 기울기 사진의 (CropLeft, CropTop)과 (CropRight, CropBottom)은 축 정렬 사각형이 아니라 **회전된 크롭 사각형의 마주 보는 두 꼭짓점**(회전 전 센서 좌표, 정규화). 대각선 (dx, dy) = ((R−L)·W, (B−T)·H)를 CropAngle a만큼 돌리면 w = dx·cos a + dy·sin a, h = −dx·sin a + dy·cos a가 크롭 크기. 로그 4건(−30.47° 3회, −45° 1회)에서 croppedDimensions와 픽셀 단위로 일치(3905×5858, 3311×4847, 2560×3571, 5376×3584; 회전 사진 "DA"는 w·h 교환). L3-2의 가정 모델(축 정렬 + 좌우만 조정)은 틀렸음
### L3-3 인수 조건 (고정)
- AC-T1 위 꼭짓점 모델로 기울기 사진의 기존 크롭 크기(w, h)와 중심을 구하고, 같은 중심·같은 회전에서 기존 크롭 안 최대 4:5(표시 방향 기준, 회전 사진은 축 교환)의 새 (w', h')를 정한 뒤 역변환 dx = w'·cos a − h'·sin a, dy = w'·sin a + h'·cos a로 두 꼭짓점을 계산해 쓴다. w·h 부호(꼭짓점 순서)는 기존 값 유지
- AC-T2 Claude 검산 예: −30.47°, 9504×6336(센서), 회전 사진, 기존 L=0.21716 T=0.468795 R=0.956719 B=0.531205 → 표시 3905×4881(4:5). −45°, 가로, L=0.166667 T=0.6 R=0.833333 B=0.4 → 4480×3584(5:4). 이 두 경우를 테스트로
- AC-T3 각도 0에서는 기존 결과와 같음(기존 테스트 유지). croppedDimensions 검증은 유지하되 보정 반복은 이 모델에서 필요 없으면 제거하거나 1회 검증만. 기울기 각도 쓰기 없음
- L3-3 결과(Codex, 0.2.7): 꼭짓점 모델로 기울기 사진 계산(중심·각도·꼭짓점 순서 유지, 기존 크롭 안 최대), 로그 4건 순방향 재현, AC-T2 두 예 일치, 각도 0은 기존과 2,000건 일치. 보정 반복 없이 쓰기 1회 + 검증 1회
- L3-3 사용자 확인(2026-11-30, 0.2.7): 모두 정상(기울인 세로·가로, 비율 유지, 기울기 없는 사진). 로그 검증=일치(−13.41°, 37.8°). L3 관문 통과, D7-a: 플러그인 방식 유지
- 남은 것: K1 키 입력 씹힘 미해결(진단 로그만), 설계 문서 D7-a에 L2·L3 변경 반영(Chat), docs/reference/lr-sdk/ 커밋 여부
- K1 사용자 결정(2026-11-30): 재현되지 않아 보류. 다시 재현되면 그때 해결(진단 로그는 앱에 유지, 재현 시 docs/reports/K1-K1-1.md의 log stream 명령으로 로그 수집)

## L4 PluginManager + 앱 플러그인 화면 (D12) — Claude·Codex 방식
- 시작 커밋: (설계 v0.28 커밋 위)
- 메모: 설계 v0.28은 L3를 "기울기 보정 사진 건너뜀, 결정 필요"로 적고 있으나 실제는 0.2.7에서 기울기 사진 지원·사용자 확인 통과(L3-3). 설계 갱신 필요(Chat)
### 인수 조건 (고정)
- AC1 빌드 시 plugins/lightroom/ClaspLR.lrplugin 폴더가 앱 번들 리소스에 폴더째 들어감(테스트 파일 plugins/lightroom/tests 는 제외)
- AC2 PluginManager(Domain, 5.1): 설치(복사, ~/Library/Application Support/Adobe/Lightroom/Modules 없으면 생성), 업데이트(설치본·번들 Info.lua VERSION 비교, L1 형식 정규식), 제거, 상태 4가지(미설치 / 설치됨 / 새 버전 있음 / 다른 버전), Finder에서 설치 폴더 열기, Lightroom Classic 실행 중이면 재시작 필요 표시. Lightroom 재시작·Plug-in Manager 설정 변경은 하지 않음
- AC3 복사·삭제 대상은 Modules 폴더 안 `ClaspLR.lrplugin` 하나로 제한(경로 검증, 심볼릭 링크·상위 경로 탈출 방지). 업데이트는 원자적으로(임시 위치에 복사 후 교체)
- AC4 7장 플러그인 행의 오류 처리(권한·복사 실패·버전 읽기 실패 등)와 화면 표시
- AC5 설정 창 사이드바 "앱 플러그인"에 화면 설계 6절대로 연결. 버튼은 누르는 즉시 실행. 제공 메뉴 표기 `파일 › 플러그인 추가 기능 › 크롭 4:5`. 안내 문구는 L1 결과(처음부터 켜짐)에 맞춤
- AC6 버전 파싱·상태 판정·경로 제한은 순수 단위 테스트(임시 폴더). 전체 테스트 통과, Swift 경고 없음, 범위 밖 변경 없음
- L4 결과(Codex L4-1, L4-2): PluginManager·PluginFiles·AppPluginsView, 번들 리소스. L4-1 후 테스트 4개 실패(/var 링크 거부) → L4-2 수정. Claude 테스트 288 통과, 경고 0. 사용자 확인 대기
- L4 사용자 확인(2026-11-30): 1~4 정상(Clasp에서 설치 → 재시작 후 메뉴 보임, Finder에서 Modules 열림, 제거 후 메뉴 사라짐, Lightroom 실행 중 재시작 안내). 판정 PASS

## Z 전체 검증 후속 수정 (Z-2) — Claude·Codex 방식
- 시작 커밋: bf65031. 사용자 지시(2026-11-30): "결정 없이 수정 가능한 것은 모두 진행"
- 대상(결정 불필요로 판단): ZF-01, ZF-02, ZF-07의 권한 안내 문구, Z-review-1 4절의 Release 잔재 정리
- 제외(결정 필요 또는 보류): ZF-03(K1 보류), ZF-04(설계 문구 — Chat에서 설계 반영), ZF-05(설정 창 다른 화면에서의 키 찾기·HUD 처리 방식), ZF-06(창 복원 확인 방식), ZF-07의 권한 재감지 시점, 설계 문서 반영 목록(Z-review-1 3절, Chat)
### 인수 조건 (고정)
- AC-Z1 (ZF-01) 일시 정지(Q3)·설정 창 열림(Q5)·Clasp 종료가 되면 이미 시작된 키 순서의 남은 단계와 대기 중인 동작을 보내지 않는다. 각 단계 전송 직전에 확인. 기존 D2 단계별 최전면 확인 유지
- AC-Z2 (ZF-02) 여러 키 동기화 중 한 키의 에코 실패 경고가 다른 키의 쓰기 성공으로 지워지지 않는다. 경고는 실패한 키가 다시 성공하거나 전체 재동기화가 성공할 때만 지움
- AC-Z3 (ZF-07 일부) Release에서 보이는 손쉬운 사용 권한 안내 문구에 "앱 열기 동작은 권한 없이 실행"(7장 예외)을 반영
- AC-Z4 Release 잔재: DeviceDiagnosticsMenu의 #endif 밖 시험 값표, PressFlashCandidate 등 Release에서 호출되지 않는 P7f 시험 타입·상수를 #if DEBUG 안으로(또는 미사용이면 제거). 동작 경로에서 쓰는 것은 그대로. 진단 로그(K1, P7g LED 바이트)는 유지
- AC-Z5 단위 테스트 추가(ZF-01 취소 경계, ZF-02 경고 유지). Debug·Release 빌드 성공, 전체 테스트 통과, Swift 경고 없음, 범위 밖 변경 없음
- Z-2 결과: docs/reviews/Z-review-1.md "후속" 절. 테스트 293 통과, Release 빌드 경고 0. 사용자 확인 대기
- Z-2 사용자 확인(2026-11-30): 1(정지 중 키 순서 취소) 생략 → NOT_VERIFIED(단위 테스트만), 2 ② 실행해 보기 정상(대상 앱 앞으로 옴), 3 키 동작 정상. 판정 PASS

## Z-3 종료 시 LED 전부 끔 (D6) — 사용자 요청 2026-11-30
- 배경: 설계 D6(종료 시 24키 끔)은 이미 결정. Z-review-1 D6 "부분": 3초 제한 안에 끝나지 않거나 채널이 준비되지 않으면 24키 쓰기가 완료되지 않을 수 있음
### 인수 조건 (고정)
- AC-Q1 정상 종료 경로 모두(메뉴 "Clasp 종료", ⌘Q, 설정 창의 종료 확인, 로그아웃·재시동·시스템 종료로 인한 종료, SIGTERM/SIGINT)에서 24키를 모두 steady + 000000으로 쓰고 에코 확인이 끝난 뒤(또는 키별 재시도 후) 종료한다. 종료를 미루는 시간 한도는 상수로, 24키 쓰기에 충분한 값으로 근거와 함께
- AC-Q2 장치 채널이 아직 열리는 중이거나 쓰기 큐가 바쁠 때도 끄기 요청이 큐에 들어가 처리됨. 진행 중인 키 동작·미리보기·재동기화는 먼저 취소
- AC-Q3 끄기 결과(성공 키 수/실패 키)를 led 로그(notice, .public)로 남김
- AC-Q4 SIGKILL(Xcode 정지 포함)·강제 종료는 처리할 수 없음을 보고서에 명시. Save 금지(D4), 직렬 큐·에코(6.6) 유지
- AC-Q5 단위 테스트(가능한 범위), 전체 테스트 통과, Release 빌드, Swift 경고 없음
- Z-3 결과(Codex): 정상 종료 경로 공통화(메뉴·⌘Q·종료 확인·로그아웃 등·SIGTERM/SIGINT), 진행 동작·미리보기·재동기화 취소 후 같은 직렬 큐에서 24키 소등·에코/재시도 대기, 한도 30초(요청당 300ms × 최악 횟수 근거, docs/reports/Z-Z-3.md), 결과 led notice. SIGKILL·Xcode 정지·강제 종료는 불가. Claude 테스트 295 통과, Release 빌드 성공, 경고 0. 사용자 확인 대기
- Z-3 사용자 확인(2026-11-30): 1 메뉴 "Clasp 종료" 시 24키 소등, 2 설정 창 열린 채 ⌘Q 시 소등 확인. 3(효과 켜진 키)은 선택 항목으로 미기록. 판정 PASS
