# L1 관문 결과 — Lightroom Classic 플러그인 뼈대

## 수동 설치 및 확인

1. macOS에서 Finder로 `~/Library/Application Support/Adobe/Lightroom/Modules`를 연다. `Modules` 폴더가 없으면 만들고, 저장소의 `plugins/lightroom/ClaspLR.lrplugin` 폴더 전체를 그 안에 복사한다. D12의 초기 상태 확인은 `ClaspLR` 설치 및 활성화 이력이 없는 환경에서 수행한다.
2. Lightroom Classic을 완전히 종료한 뒤 다시 시작한다. `File › Plug-in Manager`(현재 표시 언어 기준)에서 `ClaspLR`의 등록 여부와 최초 활성 상태를 기록한다. 처음에 꺼져 있다면 먼저 그 상태를 기록한 후, 메뉴 및 로그 확인을 위해 직접 켠다.
3. Library 모듈의 `Library › Plug-in Extras`에서 `크롭 4:5`가 표시되는지 확인한다. Lightroom 메뉴의 표시 언어와 화면에 보인 실제 메뉴 경로를 기록한다.
4. 테스트 사진을 선택하고 기존 크롭 상태를 확인한 뒤 `크롭 4:5`를 한 번 실행한다. Finder에서 SDK API Reference가 안내하는 `~/Library/Logs/Adobe/Lightroom/LrClassicLogs`를 열고, `ClaspLR` 로거 이름으로 생성된 파일에서 새 `ClaspLR: Crop 4:5 menu invoked` 메시지를 찾는다. 해당 위치에서 파일을 찾지 못하면 SDK Guide에 나온 `~/Documents/LrClassicLogs/ClaspLR.txt`도 확인한다. 실제 로그 파일의 전체 경로와 사진의 크롭 상태가 유지됐는지 기록한다.

## 확인 결과

| 확인 항목 | 결과 |
| --- | --- |
| 확인일 / 확인자 | 2026-11-29 / 사용자 |
| Lightroom Classic 버전 / macOS 버전 | 16.0.1 / macOS 27.2 |
| Plug-in Manager의 `ClaspLR` 등록 여부 | 등록됨, 오류 없이 로드 |
| 최초 활성 상태 (켜짐 / 꺼짐 / 확인 불가) | 켜짐 (사용자: "1, 2 모두 정상", 켜는 조작 언급 없음) |
| Lightroom 메뉴 표시 언어 | 한국어 |
| `크롭 4:5` 메뉴 표시 여부 | 보임 |
| 화면에 표시된 메뉴 경로 | `라이브러리 › 플러그인 추가 기능 › 크롭 4:5`. "크롭 4:5" 바로 위에 선택할 수 없는 항목 `ClaspLR`(플러그인 이름 머리글)이 보임 |
| 이번 실행의 로그 메시지 확인 여부 | 확인: `2026-11-29 22:19:30.8070000+09:00, TRACE    ClaspLR: Crop 4:5 menu invoked` 한 줄 |
| 실제 로그 파일 전체 경로 | `~/Library/Logs/Adobe/Lightroom/LrClassicLogs` 안 (SDK API Reference 쪽 경로) |
| 사진의 크롭 상태 유지 여부 | 유지 (실행해도 사진 변화 없음 — L1은 로그만 남기는 것이 의도) |
| 비고 | 판정: 통과. 크롭 동작은 다음 단계 범위 |
