# Clasp
macOS 메뉴바 앱. SayoDevice 6x4F(24키 USB 키패드)의 키를 앱별 동작에 매핑하고, 키 LED로 대상 앱의 실행 여부를 보여 준다.

## 문서
- docs/clasp-design.md: 설계 문서(기준). 결정은 4장 D1~D15, 8.8, 11장
- docs/clasp-ui.html: 화면 설계
- docs/clasp-preflight-report.md: 장치·프로토콜 사전 확인(프레임 바이트, 체크섬 근거)
- docs/clasp-action-research.md: 앱별 동작 사전조사
- docs/reference/hidprobe2.swift: 사전 확인용 프로토타입(seal(), 프레임 송수신 참고)
- docs/progress.md: 진행 기록 / docs/reviews/: 검증 보고 / docs/gates/: 관문 결과

## 환경
- Apple Silicon, macOS 27.2, Xcode 27.2, Swift 6.4.2, 최소 지원 macOS 27.0
- 본인 전용, App Sandbox 끔, Apple Development 인증서 서명
- 빌드: xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' build / 테스트: xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' test

## 코드 규칙
- 설계 문서와 다르게 구현해야 하면 멈추고 보고한다. [미확인] 사실은 추측하지 않는다
- 비공개 API(CGEventCopyIOHIDEvent, IOHIDEventGetSenderID 등)는 EventSuppressor 안에서만, dlsym으로 찾고 없으면 그 기능을 끈 채 동작한다
- 장치 쓰기: 읽기 → 바이트 패치 → 체크섬 재계산 → 쓰기 → 에코 확인(설계 6.6), 쓰기는 직렬 큐 하나로. 런타임 LED 쓰기는 Save하지 않는다(D4)
- 프레임 인덱스는 reportID를 제외한 63바이트의 [0]부터 센다(사전 확인 문서와 같은 기준)
- 동작은 대상 앱이 최전면일 때만 그 PID로 보낸다. 앞에 없으면 실행하지 않는다. 대상 앱을 앞으로 가져오는 코드는 앱 열기 동작(D15)과 설정 창 실행해 보기(②)에만 두고, 둘은 같은 활성화 코드(AppActivator)를 쓴다(D2)
- 테스트 데이터는 사전 확인 문서, hidprobe2.swift, docs/reference/captures/의 실제 장치 캡처에 기록된 바이트만 쓴다. 지어내지 않는다
- 로그: OSLog subsystem "Clasp", category device / input / action / led / ui

## 작업 방식 (단계 진행)
- 사용자가 단계 프롬프트를 주면 메인 세션은 진행과 검증을 맡는다. 코드는 직접 쓰거나 고치지 않고 implementer 서브에이전트에게 맡긴다. docs/progress.md, docs/reviews/, docs/gates/ 문서는 메인 세션이 써도 된다
- 순서
  1. 현재 HEAD 커밋을 progress.md의 해당 단계 "시작 커밋"에 적는다
  2. 단계 프롬프트의 [구현]을 implementer에게 넘긴다. 읽을 설계 문서 절도 함께 넘긴다
  3. 결과를 받으면 시작 커밋..HEAD 변경분을 보고, 빌드·테스트를 실행하고, 단계 프롬프트의 [검증]과 아래 공통 점검을 확인한다
  4. docs/reviews/<단계>-review-<번호>.md 에 판정(통과/수정 필요)과 문제(심각도 차단·주요·경미, 파일:줄, 근거 설계 절, 내용, 고치는 방향)를 적는다. 차단·주요가 있으면 수정 필요
  5. 수정 필요면 implementer에게 보고서를 넘겨 고치게 하고 3부터 반복한다. 3회를 넘기면 멈추고 사용자에게 보고한다
  6. 통과하면 progress.md 검증 결과를 적고, 태그 <단계>-pass를 붙이고, 단계 프롬프트의 [사용자 확인]을 안내하고 멈춘다. 다음 단계로 넘어가지 않는다
- implementer가 설계와 다르게 해야 한다고 보고하거나 [미확인]에 막히면 혼자 정하지 말고 사용자에게 묻는다
- 관문 단계는 docs/gates/<단계>-result.md 양식을 만들고 멈춘다
- 사용자가 확인 결과로 문제를 알려 주면 implementer에게 고치게 하고 3부터 다시 한다
- 공통 점검: 단계 범위 밖 변경 / 설계와 다른 구현과 그 이유 기록 / Swift 6 동시성 경고·오류 / 메인 스레드 밖 UI 접근 / 콜백·런루프·IOKit 리소스 해제 / 설계 7장 오류 처리 중 이 단계 관련 항목 / 비공개 API가 EventSuppressor 밖에 있는지
