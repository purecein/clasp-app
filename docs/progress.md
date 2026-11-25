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

### 설계와 달라진 점

### 사용자 확인 필요 항목

### 다음 단계로 넘길 것

### 검증 결과
