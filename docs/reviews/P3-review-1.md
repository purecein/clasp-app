# P3 검증 보고 1

- 대상: 32914b2..9ce2d23 (`[P3] 요약`)
- 판정: **수정 필요** (주요 1건)

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | clean build 성공, Swift 경고 없음. 테스트 73개 통과 |
| 쓰기가 직렬 큐 하나로만 나가는가 (6.6) | 확인 | `HIDChannel.serial`이 FIFO로 한 번에 블록 하나만 실행하고, 송신은 `Exchange.request`로만 한다. LED 쓰기는 읽기·패치·쓰기·에코 전체를 한 블록에서 한다(SayoDevice6x4F.swift `setLED`) |
| 응답을 섹션·Key ID로 대응시키는가 | 확인 | `ResponseMatch.configResponse`가 [0]·[3]·[5]·[6]을 본다. 에코는 63바이트 전체가 같은지 본다. 대응되지 않은 프레임은 `onUnsolicited`로 넘긴다. 대기 중인 요청은 하나뿐이다 |
| 읽기-수정-쓰기, 에코, 재시도 1회, Save 없음 (F6, D4) | 확인 | 보관한 프레임(없으면 읽기) → `patchLED` → 쓰기 → 에코. 시간 초과면 1회 재시도하고, 그래도 없으면 `writeWarning`(메뉴 경고). 실패하면 보관 프레임을 버린다. 코드 어디에서도 Save 프레임을 보내지 않는다 |
| 같은 장치 판단, 2대 이상 (D11) | 확인 | `DeviceIdentity.matches`: 시리얼이 있으면 VID+PID+시리얼, 없으면 VID+PID+제품명. 2대 이상이면 `firstSequence`가 가장 작은 1대를 쓰고 로그와 메뉴에 경고한다. 테스트가 있다 |
| ledState 무효화, 이벤트 서비스 ID 갱신 (6.4, 6.5, D1) | 확인 | 연결(`connect`)과 해제(`disconnect`) 때 ledState와 보관 프레임을 비운다. `DeviceCatalog.update`가 연결·해제·이벤트 서비스 등장 때마다 선택 장치의 A·B 이벤트 서비스 ID를 다시 계산해 `idStore`에 넣는다. 선택 장치가 없으면 비운다. 잠자기에서 깨면 다시 확인한다 |
| P1 대조 방식 유지 | 확인 | `SuppressionPolicy.evaluate`는 바뀌지 않았다. `KeypadIDStore`만 `set(_:)`으로 단순화했다. 실행 로그에서 A.events=0x100002d70 / B.events=0x100002d72가 suppressor로 전달됨 |
| 응답 확인을 선택 장치에만 보내는가 | 확인 | 드라이버는 선택 장치의 벤더 인터페이스에만 만든다. `HIDTransport`는 매니저를 열지 않고 다른 장치는 열지도 보내지도 않는다 |
| IOKit 객체 해제, 콜백 컨텍스트 수명 | 확인 | iterator·entry·USB 조상 service를 release한다. 알림 포트는 stop에서 destroy한다. `HIDTransport`와 `HIDChannel`은 passRetained로 넘기고 stop/close에서 release한다. 채널을 닫을 때 콜백을 해제하고 unschedule한 뒤 버퍼를 해제한다 |
| 오류 (7장) | 확인 | IOHIDDeviceOpen이 0xe00002c5면 Karabiner 안내(로그와 메뉴). 선택한 장치가 미연결이면 "선택한 장치 미연결". 응답이 없으면 "응답 확인 실패" |
| 비공개 API | 확인 | EventSuppressor.swift 밖에 없다 |
| 캡처 기록과 테스트 데이터 | **문제** | 아래 주요 1. 나머지 세 프레임(제품명 응답, 키 매핑 응답, LED 쓰기 프레임)은 63바이트이고, 오늘 앱 로그의 송수신 바이트와 같으며 체크섬도 F5 규칙과 맞는다 |

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 주요 | docs/clasp-preflight-report.md:398 ("Key ID 20 LED 응답(섹션 0x11)") | CLAUDE.md "테스트 데이터는 사전 확인 문서에 기록된 바이트만" | 문서에 기록된 LED 응답이 **61바이트**다(0 두 개 빠짐). 앱 로그(`수신(2ms) 12 d3 13 3c …`)와 `CapturedFrameTests.led20Response`는 63바이트다. 테스트 출처로 적힌 문서와 테스트 데이터가 다르다 | 로그의 63바이트 그대로 문서를 고친다. 나머지 캡처 프레임도 길이를 다시 확인한다 |
| 경미 | Clasp/Domain/KeypadInputModel.swift (`-ClaspCaptureP3`) | D4·범위 | 실행 인자 `-ClaspCaptureP3`가 있으면 연결 때 LED를 쓰고 되돌린다(Save 없음). 개발용 경로다 | 그대로 둔다. P6 이후 정리할 때 지운다 |
| 경미 | ClaspDevice/DeviceModels.swift `isDefaultCandidate` | D11 | Magic Keyboard(Bluetooth)도 기본 필터를 통과해 후보로 보인다. 설계 필터 그대로다 | P7c 장치 선택 화면에서 다시 본다 |
| 경미 | ClaspDevice/HIDTransport.swift `openChannel` | 5.1 | 입력 리포트를 받으려고 IOHIDManagerOpen 대신 선택 인터페이스만 IOHIDDeviceOpen으로 연다. 다른 장치에 보내지 않기 위해서다(D11). 설계와 충돌하지 않고, 이유가 progress.md에 있다 | 그대로 둔다 |
