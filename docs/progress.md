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

