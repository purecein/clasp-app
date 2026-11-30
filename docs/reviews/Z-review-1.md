# Phase Z · Z-1 전체 설계 대조 검증

> Claude 인수 메모(2026-11-30): 이 보고서는 사용자 지시(implementer 미사용, 코드 수정 없이 보고만)에 따라 CLAUDE.md 위임 규칙대로 Codex가 읽기 전용 검토로 작성했다(Task Z-1). 검토 중 변경된 파일은 이 보고서 하나뿐(git status로 확인, 소스·테스트·progress 변경 없음). Claude 표본 대조: ① DeviceDiagnosticsMenu.swift의 `#endif`가 98행, 파일 끝 136행 → 98~136행 F17 값표가 Release에 포함된다는 4절 지적 사실 확인. 실행 관찰은 하지 않았으므로 판정은 모두 소스 기준이다.

## 요약

| 범위 | 충족 | 부분 | 미충족 | 해당 없음·미구현 예정 | 합계 |
|---|---:|---:|---:|---:|---:|
| R1~R3, N1~N6 | 5 | 4 | 0 | 0 | 9 |
| D1~D15 | 11 | 4 | 0 | 0 | 15 |
| 8.8 전체 | 8 | 2 | 0 | 0 | 10 |
| 7장 오류 처리 전체 | 13 | 2 | 0 | 0 | 15 |
| 전체 | 37 | **12** | **0** | 0 | **49** |

| 심각도 | ID | 우선순위 높은 문제 | 근거 |
|---|---|---|---|
| 차단 | — | 코드 검토에서 차단 결함을 확정한 건은 없다. | 실행 시점 위험은 아래와 미검증 범위를 참조한다. |
| 주요 | ZF-01 | 일시 정지 직후에도 이미 시작된 키 순서의 남은 단계가 대상 PID에 전송될 수 있다. 대기 동작도 정지했다가 다시 시작한 뒤 처음 요청 그대로 실행될 수 있다. | `Clasp/Coordinator/Coordinator.swift:237–256`, `Clasp/Domain/ActionExecutor.swift:115–132` |
| 주요 | ZF-02 | 다중 키 동기화에서 한 키의 에코가 재시도 후 실패해도 다음 키 쓰기 성공이 공용 경고를 지운다. 실패 키는 이번 배치에서 다시 처리되지 않아 메뉴 경고가 사라진 채로 남을 수 있다. | `ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift:238–257`, `Clasp/Coordinator/LEDSynchronizer.swift:197–209` |
| 주요 | ZF-03 | 일반 키보드 입력 누락 K1은 보류 상태다. 활성 이벤트 탭, 레지스트리 탐색, 동기 HID 전송이 메인 런루프를 공유한다. 이 구조와 누락 사이의 인과관계는 미확인이다. | `docs/progress.md:2130–2152`, `ClaspDevice/EventSuppressor.swift:92–94`, `ClaspDevice/HIDTransport.swift:150–160, 324–336` |
| 경미 | ZF-04 | D3·5.1의 뗌 판정과 D1의 sender 대조 목록이 구현 및 진행 기록과 다르다. | `ClaspDevice/SayoDevice6x4F/InputParser.swift:78–110`, `ClaspDevice/SuppressionPolicy.swift:28–30, 65–73` |
| 경미 | ZF-05 | 장치·플러그인·일반 화면에서 실제 키를 누르면 내부 선택은 바뀌지만 격자가 열리지 않아 찾기 표시를 볼 수 없다. 설정 창을 열 때 표시 중인 HUD도 만료까지 남을 수 있다. | `Clasp/UI/SettingsModel.swift:219–230, 292–300`, `Clasp/UI/SettingsView.swift:75–81`, `Clasp/UI/PressHUD.swift:77–84` |
| 경미 | ZF-06 | 앱이 최전면으로 바뀌면 창이 실제로 복원됐는지 확인하지 않는 성공 경로가 있다. D15의 창 복원 조건에 증거가 부족하다. | `Clasp/Domain/AppActivator.swift:74–105` |
| 경미 | ZF-07 | Release에서도 도달하는 권한 설명은 앱 열기 예외를 빠뜨리고, 권한 재감지는 다음 UI·장치 이벤트에 의존한다. | `Clasp/UI/MenuBarContent.swift:27–30`, `Clasp/UI/SettingsView.swift:118–125`, `Clasp/Domain/KeypadInputModel.swift:422–436` |

검토 기준은 `main`의 HEAD `1998458`과 현재 작업 트리다. HEAD의 설계는 v0.28이며, 검토 시작 전에 수정돼 있던 `docs/clasp-design.md`와 `docs/clasp-ui.html`은 v0.29를 표시한다. 표의 줄 번호는 작업 트리 기준이다. HEAD v0.28과 판정이 달라지는 플러그인 기울기 보정은 아래에 별도로 기록했다. 진행 기록은 중복 구간을 합쳐 대조했다.

모든 구현 판정은 소스 기준이다. `xcodebuild -version`, `xcrun swift --version`, `uname -m`, `sw_vers -productVersion`으로 로컬 환경을 확인했다. Release 항목은 프로젝트 타깃과 조건부 컴파일, 호출부로 판정했다. Release 링크 산출물, 앱 및 UI 실행, 테스트, 장치 쓰기, 실제 설정 파일 접근, Instruments·Thread Sanitizer는 수행하지 않았다. 기존 사용자 확인은 해당 출처를 표시했다.

## 1. 설계 대조

### 1.2·1.3 기본 및 비기능 요구사항

| ID | 구현 위치 | 판정 | 근거 |
|---|---|---|---|
| R1 | `Clasp/Domain/BindingStore.swift:95, 215–285`, `Clasp/Domain/SettingsDraft.swift` | 충족 | 장치별 Key ID 단위 바인딩에 앱 하나와 선택적 동작 하나를 저장하고 중복 키를 걸러낸다. 동작 미지정은 Q1의 편집 상태다. |
| R2 | `Clasp/Coordinator/Coordinator.swift:210–262`, `Clasp/Domain/ActionExecutor.swift:101–175` | 충족 | 키 누름을 바인딩과 최전면 PID에 대조하여 키 조합·순서·메뉴를 실행한다. 앱 열기는 별도 분기다. |
| R3 | `Clasp/Domain/LEDPolicy.swift:19–44`, `Clasp/Coordinator/LEDSynchronizer.swift:170–221` | 충족 | 대상 앱 실행 상태로 색·효과를 계산한다. 설치된 앱 열기 대상은 미실행 상태에도 steady로 켜며, 동작 미지정과 미설치는 끈다. |
| N1 | `Clasp.xcodeproj/project.xcproj:65`, `Clasp/ClaspApp.swift:76–89`, `Clasp/UI/ActivationPolicyController.swift:12–30` | 부분 | 메뉴바 상주 및 설정 창 전환은 구현됐다. 창이 열리면 .regular라 Dock에도 표시되며, 이 사용자 결정의 Dock 부분이 N1·8.2에 빠져 있다. |
| N2 | `Clasp/Domain/AppMonitor.swift:29–53`, `ClaspDevice/HIDTransport.swift:86–109`, `Clasp/Domain/AppActivator.swift:145–146, 177, 194–207` | 부분 | 상시 감시는 이벤트 기반이다. 앱 활성화와 열기 응답 대기에 한시적 50ms 폴링이 있고 CPU·RAM은 측정하지 않았다. |
| N3 | `Clasp.xcodeproj/project.xcproj:68–79, 110–126` | 충족 | macOS 배포 기준 27.0·Swift 6 설정이다. 로컬은 arm64, macOS 27.2.1, Xcode 27.2, Swift 6.4.2였다. |
| N4 | `Clasp.xcodeproj/project.xcproj:60–79`, `git remote` | 부분 | 개인용 로컬 앱 프로젝트와 개발 서명 설정은 확인했다. 등록된 Git remote가 없어 GitHub 호스팅과 실제 배포 이력은 미확인이다. |
| N5 | `ClaspDevice/KeypadDevice.swift`, `ClaspDevice/DriverCatalog.swift`, `Clasp/Domain/KeypadInputModel.swift:389–411`, `Clasp/UI/SettingsView.swift:25–40` | 부분 | 모듈과 드라이버 식별은 분리됐다. 제품 연결·LED 동기화·6×4 격자는 6x4F 구체 타입이나 고정 배열에 의존한다. 후속 기기 추가에 변경이 필요하다. |
| N6 | `ClaspDevice/HIDTransport.swift:134–146`, `Clasp/UI/DeviceChooserModel.swift:116–120` | 충족 | 비독점 채널을 열고 독점 충돌 시 해당 키패드의 Karabiner Modify events 설정을 안내한다. 실제 공존은 이번 검토에서 재시험하지 않았다. |

### 4장 D1~D15

| ID | 구현 위치 | 판정 | 근거 |
|---|---|---|---|
| D1 | `ClaspDevice/EventSuppressor.swift:61–121, 194–234`, `ClaspDevice/DeviceCatalog.swift:49–75`, `ClaspDevice/SuppressionPolicy.swift:25–31, 65–73` | 부분 | 이벤트 서비스 ID 선별과 미상 sender 통과가 있다. 설계에서 제외한 장치 서비스 자체 ID도 매치하며, 해당 범위는 P1 구현 결정 기록과 일치한다. |
| D2 | `Clasp/Domain/PressDecision.swift:70–91`, `Clasp/Coordinator/Coordinator.swift:225–256`, `Clasp/Domain/ActionExecutor.swift:101–132` | 충족 | 일반 동작은 실행 중인 최전면 앱 PID에만 보내며 순서 단계마다 최전면을 다시 확인한다. D15와 시험 실행에 활성화가 분리돼 있다. |
| D3 | `ClaspDevice/SayoDevice6x4F/InputParser.swift:78–110` | 부분 | 종류 10에서만 실행하고 11에서 중복 방지를 해제한다. 15는 무시하며, 문서에 없는 `00 ff 00` 표식도 요구한다. P4 사용자 결정과 일치한다. |
| D4 | `ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift:224–260, 332–341`, `Clasp/Domain/KeypadInputModel.swift:405–412`, `Clasp/Coordinator/LEDSynchronizer.swift:62–66` | 충족 | 런타임 장치 쓰기는 LED 프레임과 에코 경로만 사용하며 시작·재연결 시 전체 동기화한다. |
| D5 | `Clasp/Domain/LEDColors.swift`, `Clasp/Domain/KeyEdit.swift:213–230`, `ClaspDevice/KeypadDevice.swift`, `Clasp/Domain/LEDPolicy.swift:28–40` | 충족 | 바인딩별 색과 기본값이 있고 소등은 000000과 steady 조합이다. |
| D6 | `Clasp/ClaspApp.swift:25–49`, `Clasp/Domain/KeypadInputModel.swift:515–545`, `Clasp/Coordinator/LEDSynchronizer.swift:248–263` | 부분 | 정상 경로에서 전체 소등을 시도하고 탭을 정리한다. 3초 제한 또는 채널 미준비 상태에서는 24키 쓰기가 완료되기 전에 종료할 수 있다. |
| D7 | `Clasp/Domain/ActionSpec.swift`, `Clasp/Domain/ActionExecutor.swift:101–175`, `plugins/lightroom/ClaspLR.lrplugin/Info.lua:7–14`, `plugins/lightroom/ClaspLR.lrplugin/CropFourByFiveTask.lua:155–175, 250–314` | 충족 | D7-a는 Lightroom 메뉴 플러그인으로 구현됐다. 일반 uiElement와 D7-b의 external은 해당 없음·미구현 예정으로, 각각 범위 제외와 보류다. v0.29의 기울기 지원도 소스에 있다. |
| D8 | `Clasp/UI/KeyGridView.swift:17–69`, `Clasp/UI/BulkEditorView.swift:20–60`, `Clasp/Domain/BulkEdit.swift` | 충족 | 개별 및 다중 편집, 앱·색·효과 적용, 앱 열기 키 효과 제외, 키별 저장을 지원한다. |
| D9 | `Clasp/Domain/BindingStore.swift:95–115, 215–281`, `Clasp/UI/SettingsModel.swift:337–344`, `Clasp/UI/KeyGridView.swift:89–92` | 충족 | 키 이름을 바인딩과 별도로 저장하고, 바인딩 삭제 후에도 키 이름을 유지하며 격자에 표시한다. |
| D10 | `Clasp/Domain/LEDColors.swift`, `Clasp/UI/KeyEditorView.swift:172–233`, `Clasp/UI/BulkEditorView.swift:132–162` | 충족 | 분류된 팔레트와 HEX 입력을 제공한다. 물리 라벨 대비와 팔레트 최종값은 설계상 미확인이다. |
| D11 | `ClaspDevice/DeviceListing.swift`, `ClaspDevice/DeviceCatalog.swift:49–75`, `Clasp/UI/DeviceChooserModel.swift:124–168`, `Clasp/Domain/KeypadInputModel+DeviceSelection.swift:24–76` | 충족 | 후보 필터·드라이버 제안·선택 대상만 확인·식별 정보 매치·한 대 선택·장치별 전환이 있다. 첫 설정 화면은 `Clasp/ClaspApp.swift:54–66`에서 연다. |
| D12 | `Clasp.xcodeproj/project.xcproj:18`, `Clasp/Domain/PluginManager.swift:101–170`, `Clasp/Domain/PluginFiles.swift:29–123`, `Clasp/UI/AppPluginsView.swift:51–136` | 충족 | 번들 리소스로 등록하고 Modules 폴더 설치·버전 비교·교체·제거·Finder 열기·재시작 안내를 구현했다. 첫 활성화 문구는 L1 사용자 확인을 반영한다. |
| D13 | `Clasp/UI/PressHUD.swift:21–105`, `Clasp/UI/PressHUDView.swift:32–85`, `Clasp/UI/PressHUDScreen.swift:37–50`, `Clasp/Coordinator/Coordinator.swift:265–278` | 충족 | 비활성 클릭 통과 패널, 결과별 표시, 화면 선택, 즉시 교체 및 새 HUD의 설정 창 가드가 있다. 이미 표시된 HUD는 Q7 행을 참조한다. |
| D14 | `ClaspDevice/LEDEffect.swift:15–111`, `Clasp/Domain/BindingStore.swift:333–404`, `Clasp/UI/LEDEffectEditorView.swift:19–110`, `ClaspDevice/SayoDevice6x4F/FrameCodec.swift` | 충족 | 프리셋·직접 입력·모양/트리거, 바로 4·서서히 3, 보존 바이트, 효과 저장 및 steady 소등이 대응한다. 장치 타이밍·미확인 효과 조합은 이번에 실측하지 않았다. |
| D15 | `Clasp/Domain/AppActivator.swift:42–146`, `Clasp/Domain/AppMonitor.swift:97–110`, `Clasp/Domain/LEDPolicy.swift:19–23`, `Clasp/UI/KeyEditorView.swift:70–82` | 부분 | 앱 단위 열기·권한 예외·LED steady 고정이 있다. 재열기 뒤 창 복원 안착을 확인하지 않고 PID 최전면만으로 성공하는 분기가 있다. |

### 8.8 화면 제안 및 확인 사항

| ID | 구현 위치 | 판정 | 근거 |
|---|---|---|---|
| 제안 ① | `Clasp/UI/ActionEditorView.swift:166–202`, `Clasp/UI/MenuPickerModel.swift`, `Clasp/Domain/MenuTree.swift:50–104` | 충족 | 실행 중·AX 권한 상황에서 보이는 메뉴 트리를 읽고 목록 선택과 직접 입력을 제공한다. |
| 제안 ② | `Clasp/UI/SettingsModel.swift:104–121`, `Clasp/Domain/TrialRun.swift:40–59`, `Clasp/Coordinator/TrialRunner.swift:17–42` | 충족 | 편집본 시험 실행, 일반 동작의 실행 중 제한·활성화, 앱 열기의 미실행 예외가 있다. |
| 제안 ③ | `Clasp/UI/SettingsModel.swift:130–159`, `Clasp/Domain/LEDPreview.swift:24–25`, `Clasp/Coordinator/LEDSynchronizer.swift:124–167` | 충족 | 저장 전 색·효과를 한 키에 적용하고 3초 뒤 목표 복귀를 예약한다. 일괄 UI도 최저 번호 한 키를 사용한다. |
| Q1 | `Clasp/Domain/LEDPolicy.swift:19–41`, `Clasp/UI/KeyEditorView.swift:28` | 충족 | 동작 미지정 키는 목표 LED가 꺼지고 동작 탭에서 별도 표시한다. |
| Q2 | `Clasp/Domain/BulkEdit.swift`, `Clasp/UI/SettingsModel.swift:379–406`, `Clasp/UI/BulkEditorView.swift:56–61, 115–124` | 충족 | 변경되는 앱과 삭제 대상 동작을 계산해 확인하고, 색만 바꿀 때는 동작을 유지한다. |
| Q3 | `Clasp/Coordinator/Coordinator.swift:152–161, 215–256`, `Clasp/Coordinator/LEDSynchronizer.swift:84–90, 181–205`, `Clasp/Domain/ActionExecutor.swift:115–132` | 부분 | 입력 차단 유지·소등·HUD 차단·재개 동기화가 있다. 시작된 키 순서에는 정지 후 남은 단계 취소 경로가 없다. |
| Q4 | `Clasp/UI/SettingsModel.swift:164–184, 416–435`, `Clasp/UI/SettingsWindowTracker.swift:110–116`, `Clasp/ClaspApp.swift:25–39`, `Clasp/UI/AppPluginsView.swift:101–109` | 충족 | draft 저장·취소, 창 닫기·종료·장치 전환 확인, 즉시 적용하는 별도 화면 버튼이 있다. |
| Q5 | `Clasp/Coordinator/Coordinator.swift:215–220`, `Clasp/UI/SettingsModel.swift:292–300`, `Clasp/UI/SettingsView.swift:75–81` | 충족 | 창이 열려 있을 때 새 입력은 키 선택 경로만 타며, 격자 외 화면의 표시 차이는 ZF-05에 기록했다. |
| Q6 | `Clasp/UI/PressHUDScreen.swift:18–34, 40–50`, `Clasp/Domain/AppMonitor.swift:63–79` | 충족 | 대상 앱의 앞쪽 일반 창과 가장 넓게 겹치는 화면을 고르고, 창이 없으면 마우스 화면을 고른다. |
| Q7 | `Clasp/Coordinator/Coordinator.swift:265–277`, `Clasp/UI/SettingsModel.swift:219–230`, `Clasp/UI/PressHUD.swift:77–84` | 부분 | 설정 창이 열린 뒤 새 HUD는 띄우지 않는다. 창을 열기 직전에 띄운 HUD를 즉시 내리는 처리는 없다. |

### 7장 오류와 예외 처리

| 설계 줄 및 상황 | 구현 위치 | 판정 | 근거 |
|---|---|---|---|
| 573 선택한 장치 미연결 | `Clasp/Domain/KeypadInputModel.swift:389–404, 466–499`, `Clasp/Domain/MenuBarStatus.swift:54–85` | 충족 | 연결 해제에서 드라이버를 닫아 키 입력을 끊고 메뉴바 상태를 계산한다. |
| 574 선택된 장치 없음 | `Clasp/ClaspApp.swift:54–66`, `Clasp/Domain/SettingsNavigation.swift` | 충족 | 설정 창을 자동으로 호출하고 장치 화면을 선택한다. |
| 575 응답 확인 실패 | `Clasp/UI/DeviceChooserModel.swift:85–120, 124–155`, `Clasp/UI/DeviceChooserView.swift:160–180` | 충족 | 실패 상태와 재확인, 경고 후 계속 사용 확인을 제공한다. 저장 후 드라이버가 다시 응답을 확인한다. |
| 576 같은 식별 정보의 장치가 2대 이상 | `ClaspDevice/DeviceCatalog.swift:62–75`, `ClaspDevice/DeviceModels.swift`, `Clasp/UI/MenuBarContent.swift:36–38` | 충족 | 첫 인식 순서의 매치를 선택하고 중복 수를 메뉴에서 경고한다. |
| 577 플러그인 복사·삭제 실패 | `Clasp/Domain/PluginManager.swift:147–170, 218–219`, `Clasp/UI/AppPluginsView.swift:22–24, 51–65` | 충족 | 오류 표시와 로그, 별도 Finder 열기를 제공한다. |
| 578 플러그인 변경 시 대상 앱 실행 중 | `Clasp/Domain/PluginManager.swift:141–164`, `Clasp/UI/AppPluginsView.swift:116–136` | 충족 | 변경 전후 실행 인스턴스의 재시작 상태를 안내한다. 자동 재시작 호출은 없다. |
| 579 HID 열기 실패 0xe00002c5 | `ClaspDevice/HIDTransport.swift:134–146`, `Clasp/UI/DeviceChooserModel.swift:116–120`, `Clasp/Domain/KeypadInputModel.swift:502–510` | 충족 | 독점 오류를 식별해 메뉴와 장치 화면에서 Karabiner 설정을 안내한다. |
| 580 쓰기 에코 없음 | `ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift:238–257, 332–341`, `Clasp/UI/MenuBarContent.swift:39–41` | 부분 | 1회 재시도와 메뉴 경고 경로가 있다. 후속 성공에서 앞선 키의 경고가 사라진다(ZF-02). |
| 581 손쉬운 사용 권한 없음 | `Clasp/Domain/ActionExecutor.swift:74–105`, `Clasp/Domain/KeypadInputModel.swift:129–140, 422–447`, `Clasp/UI/MenuBarContent.swift:27–30` | 부분 | 일반 동작은 막고 앱 열기는 허용한다. 재실행 없이 다음 관련 이벤트에서 탭을 재시도하며, 공통 안내 문구에는 앱 열기 예외가 없다. |
| 582 이벤트 탭 비활성화 | `ClaspDevice/EventSuppressor.swift:178–193` | 충족 | 비활성화 사유를 기록하고 탭을 다시 켠 뒤 성공 여부를 로그에 남긴다. |
| 583 sender ID 미상 | `ClaspDevice/SuppressionPolicy.swift:65–69`, `ClaspDevice/EventSuppressor.swift:105–119, 200–205` | 충족 | nil·0 sender를 통과시키며 횟수를 집계하고 탭 중지 시 기록한다. |
| 584 대상 앱 실행 중·백그라운드 | `Clasp/Domain/PressDecision.swift:70–101`, `Clasp/Coordinator/Coordinator.swift:232–234, 265–278` | 충족 | 실행하지 않고 해당 HUD 결과만 생성한다. HUD가 꺼졌을 때 실패 알림 분기에 해당하지 않는다. |
| 585 동작 실행 실패 | `Clasp/Domain/ActionExecutor.swift:85–95, 159–175`, `Clasp/Coordinator/Coordinator.swift:265–278`, `Clasp/Coordinator/FailureNotifier.swift:11–53` | 충족 | 실패 로그와 HUD 또는 실패 1건당 알림을 제공한다. 알림 권한이 없으면 로그만 남는다. |
| 586 바인딩 앱 미설치 | `Clasp/UI/KeyGridView.swift:107–116`, `Clasp/Coordinator/LEDSynchronizer.swift:213–221`, `Clasp/Domain/AppActivator.swift:42–61` | 충족 | 격자에 미설치를 표시하고 LED 목표는 끔이다. 앱 열기는 미설치 실패 결과를 남긴다. |
| 587 앱 열기 실패 | `Clasp/Domain/AppActivator.swift:42–61, 93–126`, `Clasp/Coordinator/Coordinator.swift:245–277` | 충족 | 앱 열기 오류·최전면 시간 초과를 실패로 기록하고 HUD 또는 알림 경로에 전달한다. |

## 2. 화면 설계 HTML과 SwiftUI 차이

화면 렌더링과 실행 상태는 관찰하지 않았다. 다음은 HTML 도식·설명과 SwiftUI/AppKit 소스에서 확인한 구성 차이다. 도식의 예시 앱 이름·버전·바인딩은 실제 데이터에 따라 달라진다.

| HTML 절·제목 | 코드 기준 차이 | 코드 근거 |
|---|---|---|
| 1. 메뉴바 메뉴 | OS 메뉴와 SF 심볼을 사용한다. 도식의 네 상태 외에 중복 장치, 설정 파일 오류, 에코 실패, 탭/연결 상태 문구를 추가한다. 권한 경고는 앱 열기 예외를 설명하지 않는다. Debug에서만 개발 하위 메뉴가 추가된다. | `Clasp/ClaspApp.swift:76–84`, `Clasp/Domain/MenuBarStatus.swift:12–32, 54–106`, `Clasp/UI/MenuBarContent.swift:20–92` |
| 2. 장치 선택 | 하단 버튼 줄은 두 열 전체 아래에 있다. 기존 선택이 없으면 취소 버튼이 없고, 중복·보호 중·작업 중·오류 상태가 추가된다. 드라이버 선택에는 ‘선택 안 함’이 있다. 시리얼 표시는 장치 보고값에 따라 달라진다. | `Clasp/UI/DeviceChooserView.swift:15–27, 93–130, 144–153, 186–204` |
| 3. 설정 창 — 키 하나 선택 | 저장·취소는 우측 열 아래가 아니라 키 배치 내용 영역 전체 폭을 사용한다. 격자와 편집부는 스크롤 영역이다. 동작 탭에는 ‘동작 없음’ 세그먼트와 시험 실행 상태가 추가되고, 앱을 고르기 전에는 색·효과가 비활성이다. 격자 칸 형태는 9절 행을 참조한다. | `Clasp/UI/SettingsView.swift:84–115, 155–170`, `Clasp/UI/KeyEditorView.swift:27–99` |
| 3-1. LED 효과 세부 설정 | 세부 설정 높이 200pt를 확보한다. steady에서는 도식의 ‘세부 설정 없음’ 문구 대신 빈 영역을 쓴다. fade 계열 속도 필드를 숨기며 도식의 전용 설명 대신, ‘한 번 깜박’ 외 모양에서 확인 범위 안내를 표시한다. | `Clasp/UI/LEDEffectEditorView.swift:36–110` |
| 4. 설정 창 — 여러 키 일괄 지정 | ‘선택한 키에 적용’은 두 탭 공통 하단에 있다. 여러 키를 선택해도 미리보기는 최저 번호 한 키만 켠다. 대상 앱이 없는 키의 색·효과 제외와 앱 열기 키의 효과 제외를 안내하며, 확인창은 동작 보유 수와 실제 삭제 수를 구분한다. | `Clasp/UI/BulkEditorView.swift:24–61, 115–124, 150–159, 201–217`, `Clasp/UI/SettingsModel.swift:138–159` |
| 5. 설정 창 — 실제 키로 찾기 + 권한 없음 배너 | 배너는 키 배치 외 사이드바 화면에도 표시되고 자체 ‘시스템 설정 열기’ 버튼이 있다. 키 찾기는 1.2초 점선이며 격자 외 화면에서는 내부 선택만 바뀐다. 권한 안내에 앱 열기 예외가 빠져 있다. | `Clasp/UI/SettingsView.swift:52–81, 118–125`, `Clasp/UI/SettingsModel.swift:292–300`, `Clasp/UI/KeyGridView.swift:137–141` |
| 6. 앱 플러그인 | 상태별 예시 카드 대신 하나의 카드가 변경된다. 첫 활성화 안내는 L1 확인에 맞춰 ‘처음 설치하면 켜진 상태’로 표시한다. 복사·삭제·버전 오류와 실행 중/재시작 필요 상태를 동적으로 표시한다. | `Clasp/UI/AppPluginsView.swift:12–35, 70–136` |
| 6-1. 일반 | 세 토글은 즉시 반영된다. 로컬 로그인 항목 상태·승인 경로·실패와 설정 파일 보호 메시지가 추가된다. | `Clasp/UI/GeneralSettingsView.swift:15–57`, `Clasp/Domain/LoginItem.swift:35–43, 57–87` |
| 7. 키 누름 표시 | 결과별 고정 크기 패널을 사용하고 일반 1.2초·실패 2.2초 뒤 0.25초 페이드한다. 동작 미지정 변형도 구현돼 있다. 기존 HUD의 수명은 설정 창을 열어도 유지될 수 있다. | `Clasp/UI/PressHUD.swift:45–105`, `Clasp/UI/PressHUDConfig.swift:12–19`, `Clasp/UI/PressHUDView.swift`, `Clasp/UI/SettingsModel.swift:219–230` |
| 8. 동작 편집 영역 | 한 줄 키 조합과 기록 버튼으로 표시하며, 기록 중에는 ‘키를 누르세요…(Esc 취소)’ 버튼이 있다. 순서 이동은 드래그 핸들 대신 위·아래 버튼이며 기본 지연은 첫 단계 0ms, 이후 200ms다. 메뉴 경로는 칩 형태 도식에 비해 각 단계가 삭제 가능한 텍스트 필드다. 앱 열기 설명과 별도 ‘동작 없음’ 상태가 있다. | `Clasp/UI/ActionEditorView.swift:69–200`, `Clasp/Domain/ActionSpec.swift` |
| 9. 칸 상태 | 일반 바인딩은 LED 상태를 색 점 대신 텍스트로 표시한다. 켜진 앱 열기 키에는 색 점을 쓴다. 빈 키에는 상태 요소가 없다. 앱 아이콘 자리와 미설치 주황 점선 테두리 대신 앱 이름·‘앱 미설치’ 문구와 일반 테두리를 쓴다. ‘동작 미지정’은 보조색이다. 점등 상태는 draft 정책값이므로 일시 정지·장치 해제·쓰기 실패·미리보기 중 실제 LED와 다를 수 있다. | `Clasp/UI/KeyGridView.swift:86–141`, `Clasp/UI/SettingsModel.swift:447–452` |
| 10. 화면 설계에서 정한 것 | 결정표다. ②의 ‘대상 앱 실행 중일 때만’에는 미실행 앱 열기 예외가 빠져 있다. 실제 구현에서 ②는 해당 예외를 허용하고, ③은 다중 선택에서도 한 키에 적용한다. Q3·Q7의 실행 경계는 1절에 기록했다. | `Clasp/Domain/TrialRun.swift:40–59`, `Clasp/Coordinator/TrialRunner.swift:17–22`, `Clasp/UI/SettingsModel.swift:138–159` |

## 3. 진행 기록의 설계 차이 및 사용자 결정

아래 출처는 모두 `docs/progress.md`의 줄 번호다. 1–870줄과 872줄 이후에 반복된 단계는 해당 행에 함께 표시했다. **미반영**은 문구가 없거나 현재 코드와 어긋나는 항목, **부분 반영**은 상위 원칙만 들어간 항목, **반영됨**은 최신 설계에 들어간 항목이다. 폐기된 시도나 운영 결정은 아래 별도 표에 적었다.

| 단계·진행 기록 | 결정 및 차이 | 반영할 설계 절 | 현재 설계 문서 상태 |
|---|---|---|---|
| P0 22–24 / 891–893 | 장치 계층을 별도 ClaspDevice 모듈로 분리, 이후 장치용 로그 정의 추가 | 5.1, 7장 로그 | 부분 반영. 계층·로그 범주는 있다. 모듈 경계와 실제 `Clasp` 로거의 공유 모듈 정의 위치(`ClaspDevice/Logging.swift:11–17`)는 미기재다. |
| P1 69–73 / 938–942 | IOHIDEventService ID 매치로 전환, A·B 및 장치 자체 ID 매치 유지 | D1, 5.1–5.2, 6.5 | 부분 반영. A와 선택적 B 이벤트 서비스는 반영됨. 문서는 장치 자체 ID를 명시적으로 제외한다. |
| P1 71–72 / 940–941 | 늦게 나타나는 이벤트 서비스 알림 재탐색, ClaspDevice 정적 링크 | D1, 5.1–5.2 | 미반영. 연결마다 다시 찾는 정책은 있으나 알림·정적 링크는 없다. |
| P1 73 / 942, P3 229–232 / 1098–1101 | 초기에는 HID Open 없음. P3에서 매니저는 열거만, 선택 인터페이스를 비독점 Open하고 0xe00002c5 경고 | 5.1, 7장 | 부분 반영. 오류 행은 반영됨. 매니저와 채널의 역할 분리는 생략돼 있다. |
| P1b 132–133 / 1001–1002 | 앞 앱만 대상으로 D2 변경, 실제 수정키는 flagsChanged 전송, 앱 테스트 타깃 추가 | D2, 5.3, 10장 | D2 반영됨. flagsChanged와 테스트 타깃은 구현 세부로 미기재다. |
| P2 182–185 / 1051–1054, P3 230 / 1099 | 제품명은 고정 오프셋·길이 바이트 대신 UTF-16LE 포함 여부로 확인, Save 응답은 기록된 6바이트 접두부만 판별 | F8·F11, 5.1 | 부분 반영. 제품명 포함은 명시, 길이 바이트와 Save 응답의 판별 범위는 생략됐다. |
| P3 255–270 / 1123–1140 | 시험 기기 시리얼 보고. 재연결·재시동 서비스 ID 갱신, 재연결·잠자기·재시동 후 차단 유지 | D1, D11, 9장 | 미반영. 설계는 여전히 P3 미확인이다. 잠자기 후 ID 자체는 로그 증거가 없다. |
| P4 300–303 / 1169–1172 | 11만 뗌 신호로 사용, 15 무시, `00 ff 00` 표식 유지 | D3, 5.1 | 미반영. D3·5.1은 여전히 11·15를 사용한다고 적고 표식은 없다. |
| P4 후속 347–348 / 1216–1217 | 기록 기반 24키 테스트 복원 | 10장 P4 | 해당 없음. 구현·설계 차이 없음으로 기록됐다. |
| P5 372–373 / 1241–1242 | 연결 시 보관 프레임과 ledState를 구분해 전체 쓰기, 정상 종료 때 전체 소등 | D6, 6.4–6.5 | 반영됨. 종료 대기 시간과 오류 방어 조건은 미기재다. |
| P6a 404–409 / 1273–1278, 421 / 1290 | keystroke·keySequence JSON, 수정키 열거값, 단계 전 delayMs 범위와 기본 0/200ms | 5.3, 6.1 | 부분 반영. 동작 종류·단계 지연은 명시했고 JSON은 menu/activateApp 예시만 있다. |
| P6a 438–443 / 1307–1312 | `Binding`→`KeyBinding`, `led.offColor`는 읽고 보존만, 재개는 강제 전체 쓰기, 실행 직전/단계별 최전면 재확인, P6b 전 실패 알림 | 5.1·5.3, 6.1·6.3–6.4, 7장 | 부분 반영. 소등값, 재동기화 결과, 최전면 규칙, 최종 HUD/알림 정책은 반영됨. offColor가 현재 LED 쓰기에 쓰이지 않는다는 설명과 재확인 조건은 없다. |
| P6b 530–531 / 1399–1400 | 동작 미지정 HUD 문구, 일반 HUD 토글은 draft 외 즉시 저장, 설정 창이 열린 사이 끝나는 실패에 당시 로그만 | D13, 7장, 8.6·8.8 Q4/Q7 | 부분 반영. 동작 미지정 결과와 즉시 적용은 반영됨. 과거 알림 해석은 폐기됐고 현재는 그 경우에도 HUD 미표시·정지 아님이면 알림(`Coordinator.swift:270–278`). 경계 동작은 미기재다. |
| P7a 577–578, 605 / 1446–1447, 1473–1474 | 단일 앱 변경에도 확인 후 동작 지움, draft 기준 칸, 정지 중 키 찾기, ‘동작 없음’ 세그먼트, Cmd+Q 확인 | 8.2, 8.8 Q2–Q5 | 부분 반영. Q2 문구는 일괄 위주이며 8.2의 확인 규칙도 일괄 문단에 있다. draft 원칙은 명시하나 칸의 계산 상태는 미기재다. Q3의 정지 중 찾기 예외, 세그먼트, Cmd+Q 명시도 없다. |
| P7b 638–639 / 1507–1508 | 선택 키 중 동작 보유 수와 실제 삭제 수를 구분 | 8.8 Q2 | 부분 반영. 실제 삭제 대상 수의 확인은 규정하고 두 숫자의 구분은 생략했다. |
| P7c 667–668, 681–683 / 1536–1537, 1550–1552 | 전환 전 이전 장치 소등·채널 닫기, 사용 중 장치만 미리 선택, 드라이버가 정해지면 자동 확인 | D11, 6.4, 8.4 | 부분 반영. 선택 대상 응답 확인과 장치별 전환은 반영됨. 이전 장치 소등·연속 3회 실패 중단 및 기본 선택 동작은 없다. |
| P7d 722–725, 736 / 1591–1594, 1605 | 권한 재감지는 메뉴·앱 활성화·설정 창 표시·장치 변화. 메뉴는 시스템 설정 열기만, 권한 요청은 Debug. ‘Clasp 종료’ 문구 | 5.4, 7장, 8.1 | 부분 반영. 재실행 없이 탭 생성과 설정 경고 및 종료 기능은 반영됨. 트리거, 다음 이벤트까지 지연, Release 요청 경로 제한은 미기재다. 중복 제목 하나는 내용이 없다. |
| P7e 771–784 / 1640–1653 | ① 메뉴 말단 선택, 중복 첫 항목, 비활성 선택 가능, 5초 지연 읽기. 처음의 공백 항목 제외는 L2-3으로 바뀜 | 5.3, 8.8 ① | 부분 반영. 표시 메뉴, 공백 정규화와 동률 첫 항목은 반영됨. 5초·선택 제한은 생략됐다. |
| P7e 771–784 / 1640–1653 | ② 정지 중 버튼 허용, 활성화 뒤 Clasp로 자동 복귀하지 않음, 결과는 창에만, 150ms 안정 대기. 활성화는 2초·50ms 및 D15 이후 별도 실행 제한 | N2, D2, D15, 8.8 ② | 부분 반영. 활성화와 편집본 사용은 반영됨. 정지 예외·타이밍·복귀 및 결과 UI 동작은 없다. |
| P7e 771–784 / 1640–1653 | ③ 3초, 일괄은 최저 번호 한 키, 대체·종료/일시 정지/창 닫힘 즉시 취소 규칙 | 6.2, 8.8 ③ | 부분 반영. ‘몇 초’·한 키·목표 복귀는 규정하며 구체 시간과 일괄 대표 키·겹침 규칙은 없다. 당시 steady 전용은 P7g가 대체했다. |
| P7e 821–829 / 1690–1698 | 설정 창 동안 .regular로 Dock·⌘Tab, 닫으면 .accessory. 최소화 기능을 추가하지 않음 | N1, 8.2, 11장 | 부분 반영. 전환기 예외만 명시됐다. Dock 표시와 최소화 미지원은 없다. |
| P7f 852–858 / 1721–1727 | 당시 blink 100/100, 속도 비트 보존, steady 시간 바이트 보존, Key 20의 [23]=0/[24]=1 | F17, D14, 6.3·6.5 | 부분 반영. 원본 바이트와 효과 필드·속도 보존·steady 소등·P7g 프리셋은 반영됨. steady 시간 바이트 생략은 명시하지 않았고 100/100은 시험 기본값으로 남았다. |
| P7f 856–858 / 1725–1727 | 시험 쓰기 색 000000 폴백 제거, 진단 멤버의 Debug 경계와 주석 차이. 당시 CLAUDE.md 비수정 | D14, 6.6 | 시험 내부로 설계 반영 대상 아님. P7g가 시험 입력을 Debug로 옮겼으며 현존 Release 진단 코드는 4절 참조. CLAUDE.md 결정은 이후 변경됐다. |
| P7s 1765–1769, 1805, 1878–1880, 1898–1902, 1916 | 사이드바·탭 구조, MenuBarStatus·내비게이션 타입, 키 배치 아이콘, 일괄 적용 탭 밖/저장 전체 폭, 장치 취소는 키 배치로, 창 최소화·크기 변경 제외 | 5.1, 8.2·8.4, 화면 2·4절 | 부분 반영. 구조와 저장 영역은 반영됨. 아이콘, 구체 버튼 위치, 취소 목적지, 창 제약은 미기재다. P7g/P7h/L4 유예 기능은 이후 구현됐다. |
| P7g 1843–1846, 1952–1965 | 구 시도의 fade 사용자 설정 정규화와 일괄 변경 입력, 현행 세부 영역 고정 및 효과 미선택 시 대표 키 편집본 미리보기, 바인딩 없는 키 안내 | D14, 6.1–6.2, 8.2, 8.8 ③ | 부분 반영. fade의 속도 무시와 일괄 효과는 명시했다. 구 시도의 로드 정규화는 현행 파서에 없다. 현행은 저장 포맷을 읽고 장치 적용 때 fade 시간값을 무시한다. 고정 높이·미리보기 기본·제외 안내는 미기재다. |
| P7g 1981–2012 | Trigger 1·3 관찰로 기존 P7f 일반화를 수정. 선택지 유지, 바로 4·서서히 3, 저장 이름 유지, 실제 LED 동작 문구 정정 | F17, D14, 6.1 | 반영됨. 다른 모양·트리거 조합과 정확한 시간은 설계 미확인 유지. P7g의 속도 관찰은 정확한 시간 실측과 구별한다. |
| P7h·P7h-2 2014–2042 | 앱 열기 동작, 미실행이어도 LED 켬·steady 고정, 기존 효과 보존 및 일괄 제외 | R3, D2, D15, 6.3, 8.2, 8.8 ② | 반영됨. 결정 요약 11장의 D2 행은 D15 예외를 직접 쓰지 않아 본문 함께 참조가 필요하다. |
| L1 2044–2060, L4 2154–2165 | Lightroom Classic 16.0.1 첫 설치부터 켜짐 확인. 한 줄 Info.lua VERSION 규약, 경로 제한·원자 교체, 설치/제거 및 재시작 사용자 확인 | D12, 5.1, 8.5, 9–10장 | 부분 반영. 설치 관리 기능과 버전 비교는 규정한다. D12는 첫 활성화 미확인으로 남았고 8.5는 첫 활성화 안내만 언급한다. 버전 파싱·원자 교체 제한·L4 사용자 결과도 미기재다. |
| L2 2062–2118 | A/B 비교 허용 후 B만 유지, 파일 메뉴로 이동, 기존 크롭 중심 최대 비율, 회전 축 판별, 공백 제거 | D7-a, 5.3, 5.5 | 반영됨. 예외 `applyDevelopSettings` 한 곳, 파일 메뉴, 기준 영역, AB/DA 확인, 제목 trim 및 중복 첫째 포함. AB/DA 외 코드 실사용 미확인은 유지된다. |
| L3 2120–2128, L3-2/3 2136–2151 | 관문 제한 후 기울기도 지원하기로 결정, 0.2.6 실패 후 0.2.7 회전 꼭짓점 모델로 해결, 플러그인 유지 | D7-a, 5.5, 9–11장 | v0.29 반영됨. HEAD v0.28은 여전히 건너뜀·결정 필요다. L4 진행 기록의 갱신 요청은 작업 트리에서 해소됐다. |
| K1 2130–2135, 2142, 2151–2152 | 누락 원인 미확정, 재현 확인 보류 및 진단 로그 유지 | N2, D1, 9장 | 미반영. D1 위험과 별개로 일반 키보드 누락·보류를 명시하지 않았다. |

| 진행 기록 | 설계와의 관계 |
|---|---|
| P1b 147 / 1016 | 실패한 구현 세션 초기화와 재시도 결정. 제품 설계 항목 없음. |
| P7f 1707·1727, P7g/인계 1857–1871 | CLAUDE.md 수정 보류 후 48c1488에서 기준 수정, 959aa4e에서 절차 재편. 브랜치·태그·이전 P7s/P7g 되돌림·에이전트 환경은 운영 기록이다. 현행 제품에는 다시 구현한 P7s/P7g를 적용했다. |
| P7s 1785–1797, 1922–1927 | 검증 환경 변경과 사용자 관찰 경고 조사. 제품 설계로 결정된 동작은 위의 P7s 행에 기록했다. |
| L3 2151 | SDK 참조 자료의 커밋 여부는 저장소 운영 결정이다. 구현 기능과 별개다. |

## 4. 개발용 코드·상태와 Release 포함 여부

`Clasp.xcodeproj/project.xcproj:13–18, 39–51, 82–90, 110, 252–254`에서 Clasp·ClaspDevice 타깃, 정적 링크, Swift Release 컴파일 조건을 확인했다. ‘예’는 Release 컴파일 범위다. 호출 없는 정의의 최종 바이너리 잔존 여부와 로그 런타임 수집은 별도다.

| 항목 | 파일:줄 | Release 포함 여부 | 제안 |
|---|---|---|---|
| 개발 하위 메뉴, HUD 결과 및 최전면 앱 점검, 권한 프롬프트, 입력 차단 토글 | `Clasp/UI/MenuBarContent.swift:59–92, 110–123`, `Clasp/UI/DevMenu.swift:6–33`, `Clasp/Coordinator/Coordinator.swift:281–307`, `Clasp/Domain/AccessibilityPermission.swift:50–59`, `Clasp/Domain/KeypadInputModel.swift:165–178` | 아니오, DEBUG | 유지. 수동 진단에 쓰는 진입점이다. |
| 장치 메뉴의 정보·프레임 읽기·LED 시험·재동기화·전체 소등 | `Clasp/UI/DeviceDiagnosticsMenu.swift:6–98`, `Clasp/Domain/KeypadInputModel.swift:180–373`, `Clasp/Coordinator/Coordinator.swift:195–199` | 아니오, DEBUG | 유지. 제품 메뉴와 분리돼 있다. |
| P7f 시험용 F17 효과·트리거 값표 | `Clasp/UI/DeviceDiagnosticsMenu.swift:98–136` | 예. 메뉴를 닫는 `#endif` 뒤에 있으며 Release 호출부 없음 | 정리. DEBUG 메뉴와 같은 조건에 둔다. |
| P7f PressFlashCandidate 타입과 후보 8개 | `Clasp/Domain/PressFlashCandidate.swift:13–67`, `Clasp/Domain/KeypadInputModel.swift:78–89, 286–330`, `ClaspTests/PressFlashCandidateTests.swift` | 후보 타입은 예, 앱 버튼·상태·쓰기 및 테스트 타깃은 아니오 | 정리. 타입을 Debug/테스트 경계에 포함한다. 후보의 Trigger 1은 과거 시험값이며 제품의 Trigger 4와 섞지 않는다. |
| P7f 시험 키, 색상, 효과 시간 | `Clasp/Domain/KeypadInputModel.swift:12–25, 60–89`, `ClaspDevice/KeypadDevice.swift:56–62` | LED/후보 시험 입력은 아니오, 저수준 blink 100/100 및 고정 효과 정의는 예 | 정리. 100/100 시험 기본값과 호환 상수의 사용처를 확인해 묶거나 제거한다. 제품 프리셋 25/50/100과 구분한다. |
| P3 LED 캡처 인자와 고정 Key ID 20·빨강·1.5초·원래 색 복원 | `Clasp/Domain/KeypadInputModel.swift:344–373, 413–417` | 아니오, DEBUG | 정리. 개발 메뉴와 중복된 자동 쓰기 인자는 필요성을 재확인한다. |
| 저수준 캡처·시험 API와 원시 프레임 토글 | `ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift:60–64, 215–217, 263–306`, `ClaspDevice/HIDTransport.swift:219, 312–314, 351–353`, `ClaspDevice/SayoDevice6x4F/FrameCodec.swift`의 `keyUsage` | 예. 앱 호출부는 Debug이며 Release에서는 traceFrames 기본 false다. 채널 통계의 연결 로그 사용은 Release 공통 | 정리. 진단용 원시 프레임 열람·키 매핑 읽기·쓰기 편의 API를 제품 경로와 분리한다. 정상 채널 통계와 순수 파서는 유지할 수 있다. |
| 장치 요약·LED 요약·목록 문자열의 무조건 생성과 시험 관찰 상태 | `Clasp/Domain/KeypadInputModel.swift:37–52, 457–485`, `Clasp/Coordinator/Coordinator.swift:28–35, 165–168, 265–270`, `Clasp/UI/DeviceDiagnosticsMenu.swift:14–28` | 예. 장치 진단 출력 대부분 Debug에서 소비한다. lastPress/onPressResult의 제품 호출부 외 소비처를 찾지 못했다. | 정리. 실사용 관찰과 테스트용 상태를 구분하고 필요 없는 새로 고침의 문자열 작업을 줄인다. |
| K1 입력 차단·탭 비활성화/재활성화 로그, 상세 타이밍 토글 | `ClaspDevice/EventSuppressor.swift:53–59, 178–234`, `Clasp/Domain/KeypadInputModel.swift:39–42, 173–176, 444–449` | 예. 차단 notice·장애 로그는 활성 경로. 상세 계측 코드·상태는 컴파일되지만 이 앱에서 켜는 토글은 Debug 전용 | 유지. K1 사용자 결정대로 재현용 기본 로그를 보존한다. 상세 계측은 Debug 경계를 강화하는 정리 후보이며 탭 콜백 비용은 미측정이다. |
| P7g 실제 전송 LED 바이트와 동기화 목표 상세, HID 입력·권한 로그 | `ClaspDevice/HIDTransport.swift:332–336`, `Clasp/Coordinator/LEDSynchronizer.swift:189–208`, `ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift:194–209`, `Clasp/Domain/KeypadInputModel.swift:548–554` | 예. SDK 로그 수준과 별개로 코드가 포함된다. | 유지. 에코/효과 문제 추적에 사용한다. 상세 바이트와 전체 목표 로그는 검증 후 수준 조정 대상으로 둔다. |
| P1b 메뉴 덤프, 사용되지 않는 탭 위치 옵션, Save 코덱·캡처 도구 | `Clasp/Domain/MenuNavigation.swift:105–144`, `ClaspDevice/EventSuppressor.swift:33–36, 48, 78–84`, `ClaspDevice/SayoDevice6x4F/FrameCodec.swift:135–143, 240–242`, `docs/reference/hidprobe2.swift` | Swift 앱/장치 타입 정의는 예. 앱의 메뉴 덤프 진입점, 런타임 Save 호출과 별도 캡처 도구는 아니오 | 정리. 테스트 전용 덤퍼/탭 위치 옵션의 필요성을 정리하고, 프로토콜 증거로 남긴 캡처 도구와 Save 코덱은 유지한다. |
| 시험 설정 경로와 옛 예시 Bundle ID | `docs/progress.md:125, 431, 994, 1300`의 `~/Library/Application Support/Clasp/p1b-test.json`, `ClaspTests/SettingsScreenTests.swift:17`, `ClaspTests/BindingStoreTests.swift:44`, `ClaspTests/PluginManagerTests.swift:180` | 아니오. 옛 P1b 저장소·시험용 Logic/Lightroom 바인딩 생성 소스는 제거됐고 테스트는 임시 경로를 쓴다. 사용자 디스크에 옛 파일 존재 여부는 미확인 | 유지. 임시 테스트 경로만 유지한다. 운영 설정 기본 경로는 `Clasp/Domain/BindingStore.swift:414–420`이다. |
| 프로젝트·대상 관련 경로, Bundle ID, 장치 식별·레이아웃 고정값 | `Clasp/Domain/PluginManager.swift:79–80, 101–104`, `Clasp/Domain/PluginFiles.swift:12–17`, `Clasp/UI/AppCatalog.swift:123`, `ClaspDevice/DriverCatalog.swift`, `ClaspDevice/KeyLayout.swift`, `Clasp.xcodeproj/project.xcproj:65–79` | 예. Lightroom Modules·Lightroom ID는 D12용, /Applications는 파일 피커 시작 위치, 6x4F VID/PID·배열은 장치용 | 유지. 제품 상수다. 다른 드라이버 지원 시 배열과 구체 타입 결합을 먼저 분리한다. |
| 개발 중 선정한 지연·크기 및 종료 제한 | `Clasp/Domain/AppActivator.swift:32–35`, `Clasp/Domain/TrialRun.swift:40`, `Clasp/UI/MenuPickerModel.swift:38–48`, `Clasp/Domain/LEDPreview.swift:24–25`, `Clasp/UI/PressHUDConfig.swift:12–19`, `Clasp/Domain/KeypadInputModel.swift:110–111` | 예. 앱 활성화 1/2/10초·50ms, 시험 안정 150ms, 메뉴 지연 5초, LED 미리보기·종료 3초, HUD 1.2/2.2초 | 유지. 측정값과 사용자 동작 기준이 정해질 때 문서와 함께 조정한다. |
| Lightroom 시험 A/B/C 이력과 상시 진단 로그 | `plugins/lightroom/ClaspLR.lrplugin/Info.lua:7–14`, `plugins/lightroom/ClaspLR.lrplugin/CropFourByFiveTask.lua:155–175, 318–321`, `Clasp.xcodeproj/project.xcproj:18` | B 쓰기, 진단 로그 및 Undo 이름의 [B] 표기는 예. A/C 시험 메뉴·쓰기는 아니오 | 유지. 사용자 결정의 B 쓰기·진단이다. 시험 식별자 [B]는 대조가 끝나면 문구 정리 대상이다. |

## 5. 이전 CLAUDE.md 공통 점검

이전 제품 규칙은 `git show 48c1488:CLAUDE.md`의 19–22, 38줄로 확인했다. 앱·장치·플러그인 대상의 동작 경로와 테스트/참조 코드를 구분했다. 아래 판정은 소스 범위다.

| 점검 | 판정 | 관찰 및 검증 한계 |
|---|---|---|
| 비공개 macOS API 격리 | 충족 | 앱/장치 소스의 비공개 HID 심볼 두 개는 `ClaspDevice/EventSuppressor.swift:125–150`에 집중돼 있다. 심볼이 없으면 65–69줄에서 탭 기능을 건너뛴다. Lightroom의 문서 밖 SDK 동작은 D7-a에서 승인된 크롭 경계 쓰기이며 `plugins/lightroom/ClaspLR.lrplugin/CropFourByFiveTask.lua:155–175`에 있다. |
| 대상 앱 활성화 격리 | 충족 | 타 앱에 대한 실행·활성화·숨김 해제는 `Clasp/Domain/AppActivator.swift:42–146, 154–187`. 호출은 `Clasp/Domain/ActionExecutor.swift:74–79`, `Clasp/Coordinator/TrialRunner.swift:17–22`다. Clasp 자체 `NSApp.activate()`와 시스템 설정·Finder 열기는 별도 UI 진입점이다. |
| Save 프레임 | 충족 | `FrameCodec.swift:135–143, 240–242`의 생성·판별 정의와 테스트/참조에는 Save가 있다. Clasp 런타임에서 이 프레임을 보내는 호출부는 찾지 못했다. 장치 쓰기는 `SayoDevice6x4F.swift:226–260, 332–341`에서 직렬 LED 패치/에코 경로를 탄다. |
| 메인 스레드 밖 UI 접근 | 코드 검토에서 직접 위반 미발견 | 앱 기본 MainActor 설정(`project.xcproj:76`)과 Coordinator, HUD, 설정 창 모델/추적기가 메인 액터다. HID C 콜백은 메인 런루프 스케줄과 `MainActor.assumeIsolated`에 의존한다(`HIDTransport.swift:95, 253, 454–482`). AX 전송/메뉴 읽기의 동시 작업은 PID·AX 데이터를 처리하며, 최전면 NSWorkspace 조회는 메인 액터로 돌아온다. Swift 6 빌드·TSan·런타임 검사는 미실행이다. |
| IOKit·콜백·런루프와 관찰자 해제 | 정상 경로 확인 | `EventSuppressor.swift:85–121`에서 생성 실패 retain 해제/정상 탭 비활성화·source 제거·포트 무효화·refcon 해제. `HIDTransport.swift:113–130, 258–272, 391–439`에서 콜백/스케줄 해제·iterator/port·buffer·pending continuation 정리. `SayoDevice6x4F.swift:157–162, 181–192`의 임시 probe·disconnect 및 `KeypadInputModel.swift:538–545`의 종료 순서를 확인했다. 두 HID 클래스는 self를 retain한 refcon을 명시적 stop/close로 풀므로, 신규 호출부에서도 생명주기 계약이 필요하다. 반복 연결/해제·누수는 미측정이다. |
| 동시성·교착·성능 | 부분 | HID 직렬 대기열, 요청 ID로 타임아웃 구분, LED 세대·상태 검사를 확인했다. 키 순서 취소 경계와 K1 메인 런루프 경합 가능성은 ZF-01/03에 기록했다. 교착이나 성능 회귀를 재현하거나 배제할 런타임 계측은 없다. |
| 입력·파일 오류 경계 | 코드 검토 | 리포트 길이와 Key ID 확인, 설정 파서의 형식/중복 확인 및 백업 경로, 플러그인의 디렉터리 FD·nofollow·원자 이동을 확인했다. 근거는 `InputParser.swift:80–94`, `Clasp/Domain/BindingStore.swift:215–330, 431–512`, `Clasp/Domain/PluginFiles.swift:29–60, 91–135`다. 변경 중 오류·프로세스 종료·권한 오류를 실행 검증하지 않았다. |

### 보고서 인수 방법

1. `git status --short --branch`와 `git rev-parse --short HEAD`로 기준을 확인한다. 검토 당시 HEAD v0.28, 작업 트리 v0.29였으며 참조 SDK 폴더도 검토 전부터 미추적이었다.
2. 1절의 네 표에서 9·15·10·15개 행을 원문과 대조한다. 2절은 HTML의 제목 12개, 3절은 진행 기록 중복을 접은 결과, 4절은 타깃과 DEBUG 경계, 5절은 이전 공통 규칙을 대조한다.
3. 코드 검토 인수는 문서와 소스만 읽는다. 동작 인수가 별도로 승인되면 일시 정지 중 키 순서, 한 배치 중 에코 실패 뒤 성공, 권한 변경, HUD/키 찾기, 앱 창 복원, K1 재현을 실제 장치·macOS에서 확인한다. 이 보고서에서는 해당 검증의 결과를 추정하지 않았다.

## 후속: Z-2 수정 (Codex 구현, Claude 인수)
- 수정: ZF-01(일시 정지·설정 창 열림·종료 시 진행·대기 중 키 동작 취소, KeyActionQueue), ZF-02(키별 에코 실패 기록, 해당 키 성공 때만 해제), ZF-07 일부(권한 안내에 앱 열기 예외 문구), Release 잔재(F17 시험 값표·PressFlashCandidate·blink 100/100 시험 상수·미사용 탭 위치 옵션 등을 DEBUG로 이동·제거)
- 제외: ZF-03(K1 보류), ZF-04(설계 문구, Chat), ZF-05·ZF-06(동작 방식 결정 필요), ZF-07 권한 재감지 시점, 3절 설계 반영 목록(Chat)
- Claude 검증: xcodebuild test 293 통과·0 실패·Swift 경고 0, Release 빌드 성공·Swift 경고 0. 테스트 변경은 시험 상수 이동에 따른 대체(조건 동일)와 새 회귀 테스트(KeyActionCancellationTests, LEDWriteWarningsTests)
- 판정: PASS (사용자 확인 2026-11-30: ② 실행해 보기 대상 앱 앞으로 옴, 키 동작 정상. 일시 정지 중 키 순서 취소 실기 확인은 사용자가 생략 → NOT_VERIFIED, 단위 테스트로만 확인)
