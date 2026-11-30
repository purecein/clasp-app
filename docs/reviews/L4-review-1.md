# L4 인수 검증 1 — PluginManager + 앱 플러그인 화면

- 판정: PENDING_MANUAL_VERIFICATION (자동 검증 통과, 실제 설치·Finder·Lightroom 관찰 남음)

| 인수 조건 | 상태 | 근거 |
|---|---|---|
| AC1 번들 리소스 | PASS | Claude 테스트 빌드 산출물 Clasp.app/Contents/Resources/ClaspLR.lrplugin: Lua 5개, Info.lua 0.2.7, tests 없음. 프로젝트 파일 변경 1줄 |
| AC2 설치·업데이트·제거·상태·Finder·재시작 표시 | PASS(단위) / 실기 NOT_VERIFIED | PluginManagerTests(임시 폴더) |
| AC3 경로 제한·원자적 업데이트 | PASS(단위) | 기준 디렉터리 정규화 후 그 아래 링크 거부, 고정 대상 |
| AC4 7장 오류 | NOT_VERIFIED | 화면 표시는 사용자 확인 |
| AC5 화면 | NOT_VERIFIED | 사용자 확인 |
| AC6 테스트 | PASS | Claude xcodebuild test: 288 통과, 0 실패, Swift 경고 0 |

## 문제 이력
- L4-1 후 PluginManagerTests 4개 실패(/var → /private/var 시스템 링크를 거부). L4-2(수정 1회차)에서 기준 경로 정규화로 수정, 테스트 단언 유지 + 회귀 케이스 1개
- 경미: 파일 조작은 메인 액터 동기 실행(플러그인 크기가 작아 영향 작음)
