# Phase Z · Z-3 종료 시 LED 전부 끔

기준은 `main`의 `90070c2`다. 고정 인수 조건은 `docs/progress.md:2183–2187`, 설계 근거는 `docs/clasp-design.md:192–209,545–566`의 D4·D6·6.4·6.6이다. `docs/reviews/Z-review-1.md:55`는 기존 종료 대기의 3초 제한과 미준비 채널 생략을 부분 판정의 근거로 기록했다. 구현과 지정 빌드를 완료했다. Claude의 전체 테스트 실행 및 독립 인수 검증은 남아 있다.

## 종료 경로

표의 기존 위치는 기준 커밋의 줄 번호다. 수정 위치는 현재 작업 트리를 가리킨다.

| 경로 | 기존 동작 | 수정 후 동작 |
| --- | --- | --- |
| 메뉴바 **Clasp 종료**, 해당 메뉴에서의 ⌘Q | `Clasp/UI/MenuBarContent.swift:104–108`에서 `NSApp.terminate` 호출. `Clasp/ClaspApp.swift:25–49`에서 확인 후 준비된 드라이버에만 최대 3초 대기 | 메뉴 콜백을 공통 종료 흐름에 전달한다. 24키 처리가 끝나고 리소스를 정리한 뒤 `NSApp.terminate`를 호출한다. `MenuBarContent.swift:105–109`, `ClaspApp.swift:60–95,123–125` |
| 설정 창이 활성화된 앱 메뉴의 ⌘Q, Dock 종료, 외부 Quit Application 이벤트 | AppKit이 같은 delegate 경로로 전달 | delegate가 `.terminateLater`를 반환하고 공통 절차를 시작한다. 소등과 정리 뒤 AppKit에 한 번 응답한다. `ClaspApp.swift:53–95` |
| 설정 창의 저장 확인 | `Clasp/UI/SettingsModel.swift:166–191`에서 저장·저장 안 함·취소를 묻는다. 승인 뒤 기존 소등 경로로 진행 | 저장 성공 또는 저장 안 함 뒤 공통 소등을 시작한다. 취소와 저장 실패는 종료를 취소한다. 메뉴나 신호가 동시에 들어와도 확인과 소등은 한 번만 진행한다. `ClaspApp.swift:61–95` |
| 로그아웃·재시동·시스템 종료의 정상 종료 요청 | 전용 분기 없이 AppKit 정상 종료 콜백을 사용 | AppKit이 종료 요청을 전달하면 같은 지연·응답 경로를 사용한다. 일반 SIGTERM이 전달되면 신호 경로가 처리한다. `ClaspApp.swift:21–39,53–95` |
| SIGTERM / SIGINT | 코드에 신호 처리가 없어 기본 종료 시 소등 기회가 없음 | 시작 시 메인 큐 DispatchSource를 설치한다. 설정 창의 미저장 변경이 있으면 같은 Q4 확인을 거친다. 소등과 정리가 끝난 뒤 AppKit 종료를 호출한다. `ClaspApp.swift:21–39,60–95` |
| AppKit `willTerminate` 알림 | `Clasp/Domain/KeypadInputModel.swift:153–160,543–551`에서 탭·HID를 동기 정리 | 정상 종료 작업이 먼저 정리를 마친다. 알림은 중복 호출에 안전한 동기 정리 경로로 남는다. `KeypadInputModel.swift:155–160,565–578` |
| SIGKILL, Xcode 정지의 강제 경로, macOS 강제 종료 | 프로세스 정리 코드가 실행될 기회가 없음 | SIGKILL과 강제 종료는 처리할 수 없다. Xcode Stop처럼 정상 종료를 건너뛰는 정지도 여기에 포함된다. D6에 따라 다음 시작·재연결 시 전체 LED를 다시 동기화한다. |
| 설정 창 닫기, 다른 앱의 종료 알림 | 각각 설정 UI를 닫거나 대상 앱 LED를 재계산 | Clasp 프로세스 종료를 요청하는 경로가 아니다. 정상 종료가 진행 중이면 재계산과 미리보기 쓰기는 차단된다. |

Apple은 AppKit 종료 지연 응답 및 `loginwindow`의 종료 절차를 문서화한다. Debug와 Release 산출물의 Info.plist에서 `LSUIElement=true`와 `NSSupportsSuddenTermination`·`NSSupportsAutomaticTermination` 키의 부재를 확인했다. macOS가 에이전트에 정상 종료 기회를 주는 시간은 앱이 정할 수 없으며, 시스템이 직접 SIGKILL을 보내면 종료 소등도 실행할 수 없다. 메뉴바 모드와 설정 창이 열린 모드에서 각각 검증할 항목이다. [AppKit 종료 지연](https://developer.apple.com/documentation/appkit/nsapplication/terminatereply/terminatelater) · [Apple의 로그아웃·재시동·종료 절차](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/Lifecycle.html) · [Info.plist 종료 키](https://developer.apple.com/library/archive/documentation/General/Reference/InfoPlistKeyReference/Articles/CocoaKeys.html) · [DispatchSource 신호 처리](https://developer.apple.com/library/archive/documentation/General/Conceptual/ConcurrencyProgrammingGuide/GCDWorkQueues/GCDWorkQueues.html)

## 인수 조건과 검증 근거

| 조건 | 상태 | 근거 |
| --- | --- | --- |
| AC-Q1 | NOT_VERIFIED | 정상 종료 요청은 공통 흐름으로 들어간다. 드라이버는 캐시 상태와 관계없이 Key ID 0–23 각각에 `LEDState.off`(steady + RGB `000000`)를 적용하고 기존 에코 확인과 타임아웃 시 1회 재시도를 사용한다. 정상 종료 실기 확인이 남았다. |
| AC-Q2 | NOT_VERIFIED | 종료 확정 시 키 동작을 취소하고 미리보기·예약된 재동기화를 폐기한다. 앞선 HID 트랜잭션이 직렬 구간을 마치면 그 뒤의 종료 배치가 실행된다. 일반 LED 쓰기는 큐 진입 전과 진입 후에 차단한다. 연결 초기화 중에는 같은 FIFO에 소등 배치를 등록할 수 있다. 채널을 아직 열기 전이면 시작된 연결 작업을 기다린다. 초기화는 제품 확인을 유지하고 남은 프레임 사전 읽기를 생략한다. 실기 또는 응답 제어 HID로 교차 타이밍 재현이 남았다. |
| AC-Q3 | NOT_VERIFIED | `KeypadInputModel.swift:535–544`에서 에코로 확인된 키를 집계하고 `led.notice`의 public 필드로 성공 수와 실패 Key ID 목록을 한 번 기록한다. 시간 초과 시 진행 중과 미처리 키도 실패 목록에 포함한다. 대상 드라이버가 없으면 0/0개와 빈 목록을 기록한다. 실행 로그 관찰이 남았다. |
| AC-Q4 | PASS | SIGKILL 등의 한계를 위 표에 기록했다. 소등은 기존 `HIDChannel.serial` 및 LED 읽기·패치·에코 경로만 이용한다. Save 프레임 호출과 EventSuppressor 외 비공개 API 추가가 없음을 소스로 확인했다. |
| AC-Q5 | NOT_VERIFIED | Debug·Release·테스트 번들 빌드 성공, Swift 경고 0건. `TerminationLEDTests` 두 케이스는 장치 없이 전체 키의 steady + 000000 요청, 실패 후 계속 진행, 성공 키 집계, 취소 후 후속 요청 중단을 검사한다. 두 테스트의 심볼을 빌드 산출물에서 확인했다. 전체 테스트는 Claude가 실행한다. |

30초 제한은 종료 확인이 끝난 시점부터 계산한다. `HIDTransport.swift:223`의 요청당 300ms를 기준으로 캐시가 전혀 없고 키마다 읽기 1회와 에코가 필요한 쓰기 2회가 모두 시간 예산을 쓰면 `24 × 3 × 0.3초 = 21.6초`다. 남은 8.4초는 시작된 제품 확인·초기 읽기 또는 현재 직렬 LED 트랜잭션, HID 호출과 스케줄링을 위한 여유다. 캡처 응답은 설계 6.6 기준 17–58ms다. 이 계산은 앱의 시간 예산이다. USB 분리·열기 실패·제품 응답 실패·장치 무응답은 실패로 남을 수 있다. OS가 먼저 종료하거나 동기 HID 호출이 메인 스레드를 붙들면 앱의 제한 시간을 보장할 수 없다.

## 실행한 검증

```sh
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' -configuration Release build
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build-for-testing
```

| 실행 | 결과 | 로그 |
| --- | --- | --- |
| Debug | 종료 코드 0, 빌드 오류 0, Swift 경고 0, AppIntents 도구 경고 1 | `/tmp/clasp-Z-Z-3-debug.log` |
| Release | 종료 코드 0, 빌드 오류 0, Swift 경고 0, AppIntents 도구 경고 1 | `/tmp/clasp-Z-Z-3-release.log` |
| 테스트 컴파일 | 종료 코드 0, 두 테스트 번들 링크 성공, 빌드 오류 0, Swift 경고 0, AppIntents 도구 경고 2 | `/tmp/clasp-Z-Z-3-build-for-testing.log` |

- Xcode 27.2 (27B52)를 사용했다. AppIntents 경고는 해당 프레임워크 의존성이 없어 메타데이터 추출을 생략한다는 안내다. Xcode 시작 시 CoreSimulator 연결 진단도 있었고 지정된 macOS 빌드는 성공했다.
- `git diff --check` 통과. `plutil`로 종료 관련 Info.plist 키를 확인하고, `nm`과 `swift-demangle`로 Release 드라이버의 소등 진입점과 테스트 번들에 추가한 두 테스트를 확인했다.
- Swift 컴파일러 진단 및 소스 자가 리뷰를 수행했다. 요청의 등록·종료·타임아웃 경합, 연결 전환 중 채널 닫힘, 메인 액터 격리, FIFO 대기, 에코 처리 뒤 정리, 신호 핸들러의 약한 참조와 해제를 검토했다. 정상 시 watchdog을 취소하고 시간 초과 시 배치를 취소한 뒤 채널을 닫는다. 장치 ID 및 에코 검증, Save 정책, 기존 HID 권한 범위를 소스에서 대조했다. 별도 정적 분석기, Instruments, TSan, 실행 회귀 및 성능 측정은 수행하지 않았다.
- 위임 범위에 따라 앱 실행, 장치 쓰기, 운영 `config.json` 접근 및 Git 기록 변경을 수행하지 않았다. 작업 전에 있던 `docs/reference/lr-sdk/` 항목은 보존했다.

## Claude 독립 인수 절차

1. 최신 `build-for-testing` 산출물로 위 세 번째 명령의 마지막 동작을 `test-without-building`으로 바꿔 전체 테스트를 실행한다. 실행 계획은 `/tmp/clasp-codex-dd/Build/Products/Clasp_macosx27.2-arm64.xctestrun`이다. 앱 호스트 실행이 가능한 macOS와 독립 인수용 환경이 필요하다.
2. 6×4 키패드를 연결하고 색과 깜박임·누름 반응이 있는 키를 준비한다. 매 사례에 앱과 LED를 다시 준비해 메뉴 클릭, 메뉴의 ⌘Q, 설정 창의 ⌘Q, 설정 저장·저장 안 함·취소·저장 실패, `kill -TERM <PID>` 및 `kill -INT <PID>`를 각각 확인한다. 취소와 저장 실패 시 앱이 유지되고 소등 배치가 시작되지 않는지 확인한다. 종료 요청이 겹칠 때 확인과 결과 로그가 한 번인지 대조한다.
3. 로그아웃, 재시동, 시스템 종료는 각각 메뉴바 모드와 설정 창 활성 상태에서 확인한다. 맥의 강제 종료 경로와 구분하기 위해 앱의 최종 소등 로그와 물리 LED 상태를 함께 확인한다. 종료 전에 `log stream --level info --predicate 'subsystem == "Clasp" AND category == "led"'`로 관찰하거나, 재로그인 후 동일 predicate를 `log show --last 15m --info`에 사용한다.
4. 연결 초기화 중, 쓰기·미리보기·키 동작 진행 중, 장치 전환 중에 종료한다. 응답 제어 HID 환경에서는 선택 키에서 첫 에코만 누락, 두 에코 누락, 분리, 제한 시간 초과를 재현한다. 종료 전 0–23에 steady + `000000`이 쓰이는지, 에코 없는 키의 재시도와 나머지 키의 계속 처리가 관찰되는지, 성공 수·실패 키가 `led` notice와 일치하는지 확인한다. 종료 배치 뒤 일반 쓰기나 Save가 없어야 한다. 응답 가능한 실기에서 24/24 성공과 물리 LED 소등을 대조한다.
