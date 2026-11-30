# Phase Z · Z-2 기술 검증 보고서

작업 기준은 `main`의 `2d45544`다. 검토 보고서가 기록한 `bf65031`의 후속 커밋이며 AC-Z1~AC-Z5를 고정한 커밋이다. 구현과 지정된 빌드 검증을 완료했다. 전체 테스트 실행과 독립 인수는 Claude가 진행한다.

## 인수 조건별 근거

| 조건 | 상태 | 근거 |
| --- | --- | --- |
| AC-Z1 | NOT_VERIFIED · 소스 검토 및 테스트 컴파일 | `Coordinator`는 일시 정지 진입, 설정 창 표시, 종료 확정 시 `KeyActionQueue`의 실행 중·대기 태스크를 취소한다. 정지 해제나 창 닫힘 후에도 기존 요청의 취소 상태가 유지된다. 종료 상태는 LED 소등 대기 전에 설정한다. `ActionExecutor`는 단계 지연을 중단할 수 있고, 지연이 0인 후속 단계에서도 메인 액터에 실행 기회를 준다. 각 키 조합 앞에서 취소와 D2의 최전면 PID를 확인한 뒤 같은 액터에서 전송한다. AX 메뉴는 탐색 후 AXPress 직전에 최전면과 취소를 다시 확인한다. Q5 키 찾기와 설정 창의 실행해 보기 규칙을 유지했다. |
| AC-Z2 | NOT_VERIFIED · 소스 검토 및 테스트 컴파일 | `SayoDevice6x4F`의 직렬 쓰기 구간 안에서 시간 초과와 성공을 Key ID별로 반영한다. 실패한 키의 에코가 확인되면 그 키만 복구 처리한다. 여럿이 실패하면 가장 낮은 Key ID를 메뉴에 표시하고, 해당 키가 회복되면 남은 실패를 표시한다. 에코 실패는 기존대로 캐시를 무효화하므로 전체 재동기화는 해당 키를 다시 쓴다. 연결 경계에서 경고를 초기화하며, 이전 채널의 완료가 현재 경고나 LED 캐시를 수정하지 못하게 채널을 확인한다. |
| AC-Z3 | PASS · 소스 및 산출물 대조 | 메뉴바와 설정 창의 손쉬운 사용 권한 안내에 앱 열기가 권한 없이 실행된다는 문구를 넣었다. Release 실행 파일에서 두 문구를 확인했다. 권한 재감지 시점은 검토 제외 항목이다. |
| AC-Z4 | PASS · 빌드 및 산출물 대조 | F17 시험 값표, 후보 타입, 100/100 시험 상수, 장치 프레임 캡처 API·토글, 메뉴 덤퍼와 진단 요약을 DEBUG 범위에 뒀다. 호출이 없는 고정 효과 편의 상수, 누름 관찰 상태, 탭 위치 선택 옵션을 제거했다. 기존 LED 효과 비교 테스트는 동일한 8/0/100/100 효과 값을 픽스처로 사용한다. 제품 효과 프리셋, 순수 프레임 파서와 Save 코덱, 채널 통계, 입력 차단 진단, P7g LED 쓰기 바이트 로그를 유지했다. |
| AC-Z5 | NOT_VERIFIED · 전체 테스트 미실행 | `KeyActionCancellationTests`는 지연 0 및 5초에서의 단계 취소, 기존 대기 요청 폐기, 새 요청 실행과 D2 재확인을 다룬다. `LEDWriteWarningsTests`는 다른 키의 성공, 복수 실패, 마지막 실패 키 회복을 검사한다. Debug·Release 빌드와 테스트 번들 컴파일이 성공했고 Swift 경고 0건을 확인했다. 변경 경로는 위임 범위 안에 있다. |

## 실행한 검증

```sh
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' -configuration Release build
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build-for-testing
```

| 실행 | 결과 | 로그 |
| --- | --- | --- |
| Debug | 종료 코드 0, 빌드 오류 0, Swift 경고 0, AppIntents 도구 경고 1 | `/tmp/clasp-Z-Z-2-debug.log` |
| Release | 종료 코드 0, 빌드 오류 0, Swift 경고 0, AppIntents 도구 경고 1 | `/tmp/clasp-Z-Z-2-release.log` |
| 테스트 컴파일 | 종료 코드 0, 두 테스트 번들 링크 성공, 빌드 오류 0, Swift 경고 0, AppIntents 도구 경고 2 | `/tmp/clasp-Z-Z-2-build-for-testing.log` |

- Xcode 27.2 (27B52)를 사용했다. AppIntents 도구 경고는 프레임워크 의존성이 없어 메타데이터 추출을 생략했다는 안내다. Xcode 시작 시 CoreSimulator 연결 및 DVT 파일 형식 진단도 있었다. 경고 수는 타깃 빌드의 진단을 집계했다.
- `git diff --check`를 통과했다. `nm -j`와 `xcrun swift-demangle`로 Release 실행 파일에서 시험 값표, 후보 타입, 캡처 API, 원시 프레임 토글, 메뉴 덤퍼, 장치 요약 및 탭 위치 선택 심볼이 빠졌음을 확인했다. 심볼 근거는 `/tmp/clasp-Z-Z-2-release-symbols.log`다. 권한 예외 문구, LED 쓰기 바이트와 이벤트 탭 시작 로그 리터럴은 실행 파일을 `rg -a`로 읽어 확인했다.
- 사전에 존재한 미추적 `docs/reference/lr-sdk/`를 보존했다. 앱 실행, 장치 쓰기, 운영 설정 파일 접근 및 Git 기록 변경을 수행하지 않았다.

## 기술 리뷰 범위와 한계

- 큐, 창·정지·종료 상태, 단계 전송은 메인 액터에서 검토했다. 큐는 앞 태스크의 정리가 끝난 뒤 다음 태스크를 시작하고 완료된 핸들을 해제한다. 지연은 취소에 응답하며 AX 호출은 메인 액터 밖에서 기존 타임아웃을 사용한다. 이미 OS에 접수된 전송과 앱 활성화는 취소 전에 접수된 요청으로 남을 수 있다.
- LED 키 범위 검사, 프레임 파싱, 에코 재시도, 동일 채널 확인, 재연결과 종료 시 해제를 코드로 대조했다. 경고 갱신은 HID 직렬 구간에 있으며 실패 집합 크기는 장치 키 수로 제한된다. 장치 쓰기 프레임 구성과 Save 호출 경로에는 변경이 없다.
- 변경 경로의 자가 리뷰에서 미해결 결함을 발견하지 않았다. Swift 컴파일러 진단, diff 검사, Release 바이너리 검사를 수행했다. Instruments, TSan, 실기 HID, 실행 회귀 및 별도 정적 분석기는 실행하지 않았다. 메인 액터 지연과 자원 사용량은 측정하지 않았다.

## 독립 인수 절차

1. Claude가 위 빌드 옵션으로 최신 `build-for-testing`을 만든 뒤 같은 옵션의 마지막 동작을 `test-without-building`으로 바꿔 전체 테스트를 실행한다. 실행 계획은 `/tmp/clasp-codex-dd/Build/Products/Clasp_macosx27.2-arm64.xctestrun`에 있다. Clasp 테스트에는 앱 호스트를 실행할 수 있는 macOS 환경이 필요하다.
2. 승인된 테스트 환경에서 앞에 있는 대상 앱에 단계 지연이 있는 키 순서를 시작하고, 다른 키를 대기시킨다. 일시 정지 후 즉시 다시 시작, 설정 창 열기 후 즉시 닫기, 종료 확정의 세 경계를 각각 시험한다. 남은 단계와 기존 대기 동작의 전송이 없는지 확인한다. 대상 앱이 중간에 뒤로 가는 D2 사례와 정상 상태에서 새 키 이벤트가 실행되는 경우도 검사한다.
3. 응답을 제어할 수 있는 HID 시험 환경에서 한 키의 쓰기 에코 두 번을 누락시키고 같은 배치의 다른 키 에코를 성공시킨다. 메뉴 경고가 남는지 확인한다. 실패 키만 복구하는 경우와 전체 재동기화가 성공하는 경우에 각각 해당 경고가 해제되는지 검사한다.
4. Release에서 권한이 없는 테스트 환경의 메뉴와 설정 창 안내를 확인한다. 앱 열기 예외와 다른 동작·원래 키 입력 차단에 필요한 권한이 각각 표시되는지 확인한다.
