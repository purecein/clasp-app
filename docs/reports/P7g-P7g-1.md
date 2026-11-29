# P7g-1 기술 보고서

- 범위는 Phase P7g의 D14 LED 효과 설정이며 시작 트리는 `main`의 `dabbae7`이다.
- 구현과 Debug·Release 빌드, 테스트 컴파일을 마쳤다. B1 실기기 인수와 XCTest 실행이 남아 있다. Release 빌드에는 프로젝트의 AppIntents 메타데이터 경고가 있어 AC8의 경고 0건 조건을 충족하지 못했다.
- 이 보고서는 구현 세션의 자체 기술 검증 결과다. 독립 인수와 사용자의 장치 확인은 별도로 수행한다.

## 구현 및 이전 시도 대조

| 범위 | 54b06be에서 가져온 부분 | 이번 작업에서 추가하거나 고친 부분 |
|---|---|---|
| 설정·변환 AC1–AC2 | 효과 모델, D14 매핑, 기본 스키마 연결과 관련 테스트 패턴 | 타입이 잘못된 값도 진단. 바인딩과 효과 객체의 추가 필드를 보존. fade 계열은 저장된 속도와 시간을 UI 왕복 중 유지하고 장치 변환에서는 무시. 실측 응답으로 프리셋·직접 입력·누름 반응 조합의 프레임 검증 추가 |
| 동기화·미리보기 AC3·AC7 | 바인딩에서 효과가 포함된 목표 계산, 목표와 쓰기 캐시 비교, 효과를 전달하는 미리보기 API | 편집기 연결, 미리보기 복귀 테스트 추가. 일괄 미리보기에서 효과를 고르지 않은 경우 실제 미리보기 키의 draft 효과를 사용 |
| 설정 창 AC4–AC6 | 효과 편집 모델과 단일·일괄 draft 처리를 재사용. 격자 효과 표시 구조를 가져옴 | 현재 P7s 탭 구조에 공용 효과 편집기를 새로 배치. 조건부 컨트롤은 고정 높이의 스크롤 내부 영역에서 전환. 일괄 안내는 높이를 확보한 하단 영역에 표시하여 건너뛸 키가 보이도록 함. 전부 건너뛰는 적용은 비활성. 일부 키만 적용하면 건너뛴 키 수를 적용 뒤에도 표시. Q2 확인을 두 탭 공통 영역으로 이동 |
| Release·전송 로그 AC8–AC9 | 기존 디버그 메뉴, 에코·재시도·런타임 쓰기 경로 | 시험 입력·결과 상태와 앱의 시험 재동기화 진입점을 DEBUG 조건부 컴파일로 이동. IOHID 전송 성공 직후 LED 쓰기만 keyID와 [23]~[29]를 `led` info 공개 로그에 기록. 에코 타임아웃 뒤 재전송도 전송 성공마다 기록 |

설계 도식과 요구사항에 따른 구현이다. 직접 입력은 기존 JSON 숫자 표현에서 정확히 왕복 가능한 정수 ms를 받는다. 장치로는 반올림 후 1~255로 제한하며, 예를 들어 44ms는 6, 41ms는 5, 3000ms는 255가 된다. 일괄 선택에 공통 효과가 없으면 사용자가 편집한 효과만 일괄 적용 대상으로 삼는다. 효과를 고를 때 의존하는 8ms는 D14의 환산 기준이며 실제 장치 시간은 사용자 확인 대상이다.

## 기술 검증

기본 명령은 아래와 같다. Release는 `-configuration Release`를 추가했고 테스트 컴파일은 마지막의 `build`를 `build-for-testing`으로 바꿨다.

```sh
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
```

| 검증 | 결과 | 근거 |
|---|---|---|
| 최종 Debug | 빌드 성공, 컴파일 오류·경고 0 | `/tmp/clasp-p7g-debug-final.log` |
| Release | 빌드 성공, 컴파일 오류·경고 0, AppIntents 도구 경고 1 | `/tmp/clasp-p7g-release.log` |
| 테스트 타깃 컴파일 | 성공, AppIntents 도구 경고 3 | `/tmp/clasp-p7g-build-for-testing.log` |
| 정적 점검 | `git diff --check` 통과. 두 앱 바이너리를 `nm` 및 `swift demangle`로 확인. Debug에서 시험 상태가 확인되고 Release의 `KeypadInputModel.ledTest*`, `KeypadInputModel.pressFlash*`, `LEDTestColor`, `Coordinator.requestLEDResync`는 0건 | `/tmp/clasp-p7g-debug-symbols.txt`, `/tmp/clasp-p7g-release-symbols.txt` |
| XCTest | NOT_VERIFIED. testmanagerd 환경 제약에 따라 Claude가 실행 | Debug 테스트 번들 컴파일만 확인 |

AppIntents 경고는 메타데이터 추출기가 프레임워크 의존성 부재로 건너뛴다는 기존 프로젝트 경고다. 최종 Debug 재빌드는 메타데이터 추출 결과를 재사용했다. 초기 Debug에서는 같은 경고가 1건 발생했다(`/tmp/clasp-p7g-debug.log`). Xcode가 출력한 CoreSimulator 서비스 연결 진단에도 불구하고 macOS 대상은 빌드를 완료했다. 소스 오류 및 Swift 컴파일러 경고는 없었다.

AC2 프레임 테스트의 원본은 사전 확인 3-1의 `Captured.led20Response`다. 대상 필드만 바꿔 비교하며 나머지 인덱스와 `hidprobe2.swift` 규칙 체크섬을 검증한다. 설정·draft·LED 목표·복귀 테스트도 컴파일 확인했으며 실행 결과는 미측정이다. 실제 설정 파일에 접근하지 않았으므로 AC1의 기존 10개 설정은 실제 파일로 확인할 필요가 있다.

자체 코드 검토에서 신규 소유 리소스나 작업 큐는 확인되지 않았다. 미리보기 타이머의 약한 참조·취소·일련번호, 동기화의 메인 액터 대기열, HID 요청의 기존 직렬 실행과 에코 재시도 경로를 검토했다. 장치 쓰기는 LED 섹션으로 유지되며 Save 호출이 없다. 로그에는 keyID와 7바이트만 추가하고, 새 효과 파싱 오류는 위치와 사유를 사용한다. Instruments, 동시성 계측, XCTest 회귀 실행 및 실제 장치·화면 검증은 수행하지 않았다.

## 독립 인수 및 사용자 확인

**선행 조건**: Claude는 최신 Debug 소스로 전체 macOS 테스트를 실행한다. 사용자는 현재 설정의 복사본, SayoDevice 6x4F 및 동작을 지정한 키의 대상 앱을 준비한다. 다음 절차는 고정 AC1~AC9를 확인하기 위한 재현 순서다.

1. 프리셋·직접 입력·기존 설정을 복사본에서 읽고 저장한다. schemaVersion, 10개 LED 효과 및 모르는 필드 보존을 확인한다. 잘못된 효과는 steady와 진단 경고로 확인한다.
2. 단일 및 일괄 LED 탭에서 각 효과와 모양, 직접 입력을 왕복한다. 격자·푸터 위치가 유지되는지, 다른 값은 “여러 값”인지, 바인딩이 없는 키만 선택하거나 섞어 선택했을 때 안내가 보이는지 확인한다. 적용과 저장을 구분하고 취소 및 Q4 닫기 흐름을 확인한다.
3. 지속 깜박임은 프리셋 3개와 직접 입력을 관찰한다. 누름 반응은 Key ID 20과 추가 키에서 모양·트리거 8개를 비교한다. 대상 앱 실행 중 각 키의 누르기 전·동안·뗀 뒤와 몇 초 뒤 상태를 본다. Blink Once·Breathing Once에서 보통(50)과 느리게(100), 가능하면 빠르게(25)를 비교한다. B1은 아래 로그로 앱 저장 경로와 P7f 진단 경로의 [23]~[29]를 같은 키·색에서 대조한다. Fade 계열의 [25]와 누름 반응의 [26] 보존, [23] 상위 보존도 확인한다.
4. 대상 앱 종료·재실행, 일시 정지·해제, USB 재연결에서 끔과 저장된 효과 복귀를 확인한다. 미리보기는 세부 값이 실제 표시되는지, 3초 만료·연속 호출·창 닫기·연결 해제 뒤 최신 목표에 복귀하는지 확인한다.
5. `/usr/bin/log stream --predicate 'subsystem == "Clasp" AND category == "led"' --level info`로 `LED 쓰기` 줄을 수집한다. 로그는 OS 전송 성공 시점이며, 장치 수락 여부는 에코 결과와 장치 관찰을 함께 본다.

B1의 원인과 Blink Once·Breathing Once의 [25] 변화에 따른 실제 반응 속도는 미확인이다. D14 표에 따른 전송과 관찰을 지원하며, 관찰 증거가 생기기 전에는 별도 장치 동작 보정안을 적용하지 않았다.
