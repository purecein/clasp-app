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

### 설계와 달라진 점

### 사용자 확인 필요 항목

### 다음 단계로 넘길 것

### 검증 결과
