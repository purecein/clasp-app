# P7g-2 기술 보고서

- 시작 기준은 `main`의 `4a43099`이며, 설계 근거는 `a454a07`의 v0.26 D14, 6.1, F17 및 화면 설계 문구다.
- AC-F1~AC-F5는 `docs/progress.md`의 고정 인수 조건을 사용했다. 구현과 컴파일은 완료했다. 전체 테스트와 독립 인수는 미검증이며, 실기기 확인이 남아 있다.

## 변경 및 인수 조건별 근거

| 조건 | 구현 세션 결과 | 근거 |
|---|---|---|
| AC-F1 | PASS · 소스 검증 | `LEDEffectTrigger.triggerValue`의 바로는 4, 서서히는 3이다. `LEDPolicy`의 저장 목표와 미리보기가 같은 `deviceEffect` 변환을 사용한다. 기존 `FrameCodec.patchLEDAndEffect`가 값은 [24]에 쓰고 [23] 상위 비트와 지정되지 않은 시간 필드를 보존한다. Light Mode와 [25]·[26] 계산은 기준 소스와 일치한다. |
| AC-F2 | PASS · 소스 호환성 | `LEDEffectTrigger`의 문자열 raw value 선언은 유지했다. `BindingStore`는 기존처럼 `trigger` 문자열을 raw value로 읽고 같은 키에 raw value를 쓴다. 실제 설정의 읽기·저장 왕복은 수행하지 않았다. |
| AC-F3 | PASS · 문구 대조 | 단일·일괄 LED 탭의 공용 편집기에 한 번 깜박의 바로·서서히 선택별 D14 동작을 표시한다. 다른 모양에는 반응 전후 상태를 확인한 범위를 표시한다. 설명이 줄바꿈할 공간을 확보하도록 세부 영역의 고정 높이를 150pt에서 200pt로 조정했다. 실제 화면 배치는 미검증이다. |
| AC-F4 | NOT_VERIFIED · 전체 테스트 미실행 | `CapturedFrameTests.d14PressFlashAllEightCombinationsPreserveUntouchedCapturedBytes`의 바로 기대값만 1에서 4로 수정했다. 기존 실측 프레임과 대상 외 바이트·체크섬 검증은 유지했다. 테스트 번들 컴파일 성공 및 Swift 경고 0건을 확인했다. |
| AC-F5 | PASS · 변경 범위 대조 | 소스 2개와 테스트 1개, 이 보고서만 변경했다. P7f 개발 메뉴는 자체 숫자 후보 1·3을 사용한다. 후보 생성, 호출부와 테스트는 기준 소스와 일치한다. |

## 실행한 검증

```sh
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build-for-testing
git diff --check
```

| 검증 | 결과 | 증거 |
|---|---|---|
| 앱 빌드 | 종료 코드 0, 컴파일 오류 0건, Swift 경고 0건, AppIntents 도구 경고 1건 | `/tmp/clasp-p7g-2-build.log` |
| 테스트 컴파일 | 종료 코드 0, ClaspTests와 ClaspDeviceTests 링크 성공, 컴파일 오류 0건, Swift 경고 0건, AppIntents 도구 경고 2건 | `/tmp/clasp-p7g-2-build-for-testing.log` |
| 정적 점검 | `git diff --check` 통과. Python으로 D14 표와 선택별 문구 일치, 기준 소스 대비 변환·테스트 기대값 변경, 설정 코덱·프레임 코덱·P7f 소스 동일성을 확인 | 이 보고서의 AC-F1~AC-F5 |
| 전체 테스트 및 회귀 실행 | NOT_VERIFIED. 위임 조건에 따라 이 샌드박스에서는 컴파일만 수행했고 Claude가 실행 | `build-for-testing` 결과는 테스트 실행 결과와 구분 |

AppIntents 경고는 기존 프로젝트의 프레임워크 의존성 부재로 메타데이터 추출을 건너뛴다는 도구 진단이다. 두 명령 모두 CoreSimulator 서비스 연결 진단 후 macOS 타깃 빌드를 성공했다.

자체 코드 검토에서 새로운 소유 리소스, 작업 큐, 잠금, 권한 요청, 입력 경로는 발견되지 않았다. 정수 매핑과 화면 문자열 변경을 확인했고, 기존 LED 프레임의 직렬 쓰기·에코·재시도와 파싱 검증 경로를 소스로 대조했다. 변경 범위에서 Critical, High, Medium, Low 결함은 발견되지 않았다. Instruments, 동시성 계측, 런타임 회귀, 앱 실행, 장치 쓰기 및 실제 설정 파일 접근은 수행하지 않았다.

## 독립 인수 및 사용자 확인

선행 조건은 최신 소스에서 빌드한 macOS 앱과 테스트 타깃, 두 기존 `trigger` 값이 있는 설정 복사본, 연결된 SayoDevice 6x4F 및 실행 중인 Key 9 대상 앱이다. 아래 절차는 `docs/progress.md`의 고정 인수 조건을 확인한다.

1. Claude는 테스트 실행이 허용된 환경에서 Clasp 스킴의 macOS 전체 테스트를 실행한다. 두 테스트 타깃의 성공과 Swift 경고 0건을 확인한다.
2. 설정 복사본을 사용해 읽고 저장한 뒤 `trigger` 필드의 `pressLightUp`과 `pressFadeIn`이 왕복에서 보존되는지 비교한다.
3. 단일·일괄 LED 탭에서 누르면 반응 → 한 번 깜박을 선택한다. 바로·서서히에 따라 D14 설명이 바뀌는지 확인한다. 직접 입력을 선택했을 때 설명과 입력 안내가 모두 읽히는지도 확인한다.
4. 사용자 실기기 확인에서 Key 9를 누르면 반응 / 한 번 깜박 / 바로 / 보통으로 설정하고 저장한다. `/usr/bin/log stream --predicate 'subsystem == "Clasp" AND category == "led"' --level info`의 Key 9 LED 쓰기 줄에서 [24]=`04`를 확인한다. 처음 켜짐 → 누르면 한 번 깜박이고 꺼짐 → 꺼진 상태에서 다시 누르면 켜졌다가 서서히 꺼짐을 관찰한다.
5. 같은 키에서 서서히를 선택해 저장한다. [24]=`03`과 처음 꺼짐 → 누르면 서서히 켜짐 → 켜진 상태에서 누르면 꺼졌다가 서서히 켜짐을 확인한다. 다른 Light Mode 조합의 실기기 동작은 D14의 미확인 범위다.
