# P5 검증 보고 1

- 대상: bb0f155..1957e24 (`[P5] AppMonitor, LEDPolicy, LED 동기화와 종료 시 끄기`)
- 판정: **수정 필요** (주요 2건, 사용자 결정에 따른 것)

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | clean build 성공, Swift 경고 없음. 테스트 성공(LEDPolicyTests 11개 포함) |
| 6.3 규칙 | 확인 | `LEDPolicy.target`: 바인딩 없음·동작 미지정(Q1)·앱 미실행이면 끔(000000), 실행 중이면 바인딩 색. 테스트에 동작 미지정 → 끔이 있다 |
| 바뀐 키만 쓰기 | 확인 | `changedKeys`는 목표와 ledState가 다르거나 값이 없는 키만 고른다. 앱 실행·종료 때는 `keys(boundTo:)`로 그 앱의 키만 본다 |
| 연결 시 무효화 후 전체 | **설계와 다름** | 아래 주요 1 |
| 종료 시 끄기 경로 | 확인(설계와 다른 점 있음) | `applicationShouldTerminate`가 `.terminateLater`를 돌려주고, 끄기가 끝나거나 3초가 지나면 reply한다. 메인 세션 실행 확인: `quit app` 뒤 "종료: 24키 끔 … 끄기 끝 실패 0개 → HIDTransport 중지"가 끝까지 남았다. 이미 꺼진 키를 건너뛰는 점은 아래 주요 2 |
| Save 없음 (D4, D6) | 확인 | Save 프레임은 FrameCodec 정의 말고는 쓰이지 않는다(grep) |
| 겹침 처리 | 확인 | 요청을 대기 범위에 합쳐 두고 쓰기 루프는 하나만 돈다. 루프 한 차례마다 그 시점의 runningBundleIds로 목표를 다시 계산하고, 직렬 큐 setLED로 쓴다 |
| AppMonitor 해제·스레드 | 확인 | `queue: .main` 관찰 + `MainActor.assumeIsolated`. stop/deinit에서 관찰자를 제거한다. 인스턴스를 pid별로 추적해, 같은 bundleId가 하나라도 남아 있으면 실행 중을 유지한다 |
| 하드코딩 바인딩 | 확인 | Lightroom 0~3 앰버 FF9A00(동작 있음), 4~7 앰버(동작 없음 → 끔), Logic 8~11 시안 00E5FF. D10 팔레트 값이고 "P6a에서 설정 파일로" 주석이 있다 |
| 범위 밖 변경 | 없음 | |

## 사용자 결정 (2026-11-26)
- 연결 시 동기화: 설계 문구대로, 연결할 때마다 ledState를 비우고 24키를 모두 쓴다
- 종료 시 끄기: 설계 문구대로, 종료할 때마다 24키 모두에 000000을 쓴다(보통 1.5초 안쪽)

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 주요 | Clasp/Domain/KeypadInputModel.swift `reconcileDriver`, Clasp/Coordinator/LEDSynchronizer.swift `runLoop`, ClaspDevice/SayoDevice6x4F/SayoDevice6x4F.swift `connect` | 설계 6.4 "ledState 무효화 → 연결 시 준비 → 전체 LED 동기화", 6.2 "ledState = 장치에 마지막으로 쓴 값", 사용자 결정 | 연결 준비 때 읽은 색을 ledState에 넣고, 목표와 다른 키만 쓴다 | 연결 때는 ledState를 비운 상태로 두고(읽은 프레임은 쓰기 바탕으로만 보관, 6.5), 전체 동기화에서 24키를 모두 쓴다 |
| 주요 | Clasp/Coordinator/LEDSynchronizer.swift `turnOffForTermination` | D6, 6.4 "24키 LED 끔", 사용자 결정 | ledState상 이미 꺼진 키를 건너뛴다 | ledState와 관계없이 24키 모두에 000000을 쓴다. 3초 제한은 그대로 둔다 |
| 경미 | docs/progress.md P5 사용자 확인 항목 | - | "FF9A00/FFD…" 오타성 표기 | 고친다 |
