# P3 검증 보고 2

- 대상: 9ce2d23..6da9055 (`[P3] 캡처 기록의 LED 응답 프레임을 63바이트로 정정`)
- 판정: **통과**

## 확인한 것
- P3-review-1 주요 1: 해결됨. 사전 확인 문서 3-1 "Clasp P3 앱 캡처"의 프레임 4개(제품명 응답, Key ID 20 LED 응답, Key ID 20 키 매핑 응답, LED 쓰기 프레임)가 모두 63바이트이고 F5 체크섬 규칙과 맞는다. `CapturedFrameTests`의 데이터 4개가 문서 기록과 바이트 단위로 같다(메인 세션 스크립트로 비교)
- 코드 변경 없음. 테스트 성공
- 경미 3건(`-ClaspCaptureP3` 개발용 경로, Magic Keyboard가 후보에 보임, IOHIDDeviceOpen 사용)은 review-1대로 그대로 둔다

## P2 인계 항목 처리
- LED 패치 범위 단위 테스트: `CapturedFrameTests.patchLEDChangesOnlyIndex1_2_and_27_28_29` 등으로 추가됨(실제 응답 기반). 패치 결과가 앱이 실제로 보내고 장치가 에코한 프레임과 같다
- 실제 응답의 체크섬: LED 24키, 키 매핑 1건, 제품명 1건 모두 F5와 일치(검증 실패 0건). `parseConfigResponse`는 바꾸지 않았다
