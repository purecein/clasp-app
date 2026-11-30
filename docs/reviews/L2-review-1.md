# L2 인수 검증 1 — 크롭 4:5 (L2-1 + L2-2)

- 판정: PENDING_MANUAL_VERIFICATION (Lightroom 실기 확인과 A/B 선택 남음)

| 인수 조건 | 상태 | 근거 |
|---|---|---|
| AC1 크롭 도구 + 4:5 영역, 확정 안 함 | NOT_VERIFIED | 흐름 구현(selectTool("crop") → 계산 → A/B 쓰기). 확정 호출 없음(코드 grep). 화면 결과는 사용자 확인 |
| AC2 비동기 작업·문서 API | PASS(예외 2건 승인) | 문서 밖 쓰기는 사용자 승인 A/B 두 곳(CropFourByFiveTask.lua:43, :54)뿐. 나머지 API 위치는 L2-L2-2.md 표 |
| AC3 예외 상황 | PASS(모의) | progress.md L2 절에 정리. 실기 확인 남음 |
| AC4 계산 순수 함수 | PASS | Claude가 QA 스크립트 재실행: 46 PASS / 0 FAIL (가로 5:4, 세로·정사각형 4:5, 가운데, 비율 오차 1e-9) |
| AC5 L3 양식 | PASS | docs/gates/L3-result.md에 A/B 비교 칸 포함 |
| AC6 범위 | PASS | plugins/lightroom/, docs/gates/L3-result.md, docs/reports/만. 버전 0.2.1(L1 형식) |

## 문제
- 경미: 예외 상황(선택 없음, 기울기 보정됨 등)은 로그만 남기고 화면 안내가 없다. 키를 눌러도 반응이 없는 것처럼 보일 수 있다 → 사용자 확인 후 결정
- 경미: 경계 좌표 규약(0~1, 원점, 90° 회전 영향)은 SDK에서 확인 못 함 [미확인] → 회전 사진 실기 확인
- 경미: A는 네 번 나눠 쓰므로 중간 실패 시 일부 경계만 바뀔 수 있음. B는 크롭 도구가 열린 채로도 편집 기록(Undo)이 생길 수 있음

## 추가: L2-3 메뉴 제목 앞뒤 공백 무시 (앱)
- 결함: Lightroom 플러그인 메뉴 제목 앞뒤 공백 → 메뉴 동작 실패, 앱 메뉴에서 고르기 회색. 사용자 결정 안 A, 설계 5.3 추가(98d9b72)
- Codex 변경: MenuNavigation(경로 찾기), MenuTree(고르기 회색 규칙·저장 경로), KeyEdit(직접 입력 정규화) + 테스트
- Claude 실행 테스트: 279 통과, 0 실패, Swift 경고 0. 테스트 변경은 공백 규칙을 뒤집은 기대값(" Padded " 회색 → 고를 수 있음, 저장 경로 "Padded", 고를 수 있는 수 4 → 5)과 새 케이스(각 단계 trim, 탭·줄바꿈, 내부 공백은 그대로, 공백만인 제목은 찾지 않음). P7e 보장 테스트(모든 고를 수 있는 경로를 resolver가 찾음) 유지
- AC-M1~M4: 단위 PASS, Lightroom 실기 NOT_VERIFIED

## 추가: L2-4 파일 메뉴 이동, 기존 크롭 사진
- 메뉴: LrExportMenuItems(파일 › 플러그인 추가 기능)로 이동, LrLibraryMenuItems 제거(사용자 승인). C의 resetCrop은 API Reference LrDevelopController.html에 있음(Claude grep)
- Claude 재실행 QA: 60 PASS / 0 FAIL
- 실기 근거: 기존 크롭 세로 사진에서 B는 4:5 반영, A는 반영 안 됨 → 기본 방식을 B로 바꾸는 것을 사용자 확인 후 결정

## 추가: L2-5 기존 크롭 영역 기준 (0.2.3)
- AC-R1~R4: 단위 PASS(Claude 재실행 76 PASS / 0 FAIL). 실기 NOT_VERIFIED

## 추가: L2-6 회전 사진 좌표계 (0.2.4)
- 결함: 세로(회전) 사진에서 16:9처럼 잡힘. 원인 추정: Crop 경계가 회전 전 좌표계
- 단위 PASS(Claude 재실행 87 PASS / 0 FAIL). orientation 코드 대응은 [미확인] 가정 → 실기 로그로 확인 필요

## 추가: L2-7 정리 (0.2.5)
- 메뉴는 `파일 › 플러그인 추가 기능 › 크롭 4:5` 하나, 쓰기는 B 한 곳(CropFourByFiveTask.lua applyDevelopSettings). setValue·resetCrop 사용 없음(Claude grep). Claude 재실행 QA 53 PASS / 0 FAIL
