# L1 인수 검증 1 — Lightroom 플러그인 뼈대

- 판정: PASS (사용자 확인 2026-11-29, docs/gates/L1-result.md). AC2 PASS: 메뉴 표시·실행 시 로그 한 줄, 사진 변화 없음

| 인수 조건 | 상태 | 근거 |
|---|---|---|
| AC1 | PASS | Info.lua에 LrPluginName, LrToolkitIdentifier, VERSION 확인(Claude 열람) |
| AC2 | NOT_VERIFIED | LrLibraryMenuItems { title "크롭 4:5", file CropFourByFive.lua }. 스크립트는 LrLogger enable("logfile") + trace 한 줄뿐. Lightroom 표시는 사용자 확인 |
| AC3 | PASS | 쓴 키·API 9개 모두 보고서 표에 SDK 위치. Claude 대조: 매니페스트 키는 Sample Plugins(helloworld 등) Info.lua에도 같은 이름으로 있음, LrLogger·enable은 API Reference에 있음. PDF 쪽수는 열람하지 않음 |
| AC4 | PASS | 한 줄 VERSION 테이블 + 정규식, progress.md L1 절에 기록 |
| AC5 | PASS | L1-result.md에 설치 방법, 등록·최초 활성 상태, 메뉴 언어·경로, 로그 경로, 크롭 유지 칸 |
| AC6 | PASS | 변경: plugins/lightroom/ 2개, docs/gates/L1-result.md, docs/reports/L1-L1-1.md |

## 문제
- 경미: SDK luac 검사를 못 함(대체 LuaJIT 검사 통과). 구문 오류가 있으면 Lightroom Plug-in Manager에 오류로 보임 → 사용자 확인에서 함께 봄
- 경미: 로그 파일 위치가 SDK API Reference와 Guide에서 다름 → 양식에 두 경로
