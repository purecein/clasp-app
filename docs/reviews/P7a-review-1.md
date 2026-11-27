# P7a 검증 보고 1

- 대상: 1236e1b..3a2a59d (`[P7a] 설정 창 키 편집 기본: 격자, 키 하나 편집, draft 저장·취소, 키 찾기, 권한 배너`)
- 판정: **수정 필요** (주요 3건: 사용자 결정 2건, Q4 빈틈 1건)

## 확인한 것

| 항목 | 결과 | 근거 |
|---|---|---|
| 빌드·테스트 | 확인 | clean build 성공, Swift 경고 없음. 테스트 성공(SettingsDraftTests 18개 포함) |
| draft와 저장된 설정 분리 (Q4) | 확인 | 편집은 `SettingsDraft`에만 쌓인다. "저장"을 눌러야 `Coordinator.saveKeyEdits`가 해당 장치의 keys/bindings만 현재 config 위에 반영해 저장하고, config를 교체한 뒤 `ledSync.updateBindings`를 부른다. 저장에 실패하면 config와 LED는 그대로다. ui·pause·rejected·모르는 필드를 보존하는 테스트가 있다. implementer 실행 확인: 저장 전에는 config.json 해시가 그대로, 취소하면 되돌아가고, 저장하면 한 줄만 바뀐다 |
| 창 닫기 질문 | 확인(빈틈 있음) | `CloseGuard`가 `windowShouldClose`를 가로채 저장 / 저장 안 함 / 취소를 묻는다. Cmd+Q 종료는 묻지 않는다(아래 주요 3) |
| 설정 창 열림 시 동작 미실행·표시 없음 (Q5, Q7) | 확인 | `SettingsWindowTracker`가 NSWindow의 isVisible로 `settingsWindowOpen`을 정한다. 열려 있으면 `handleKey`가 `onKeyFound`만 부르고 돌아간다. 동작 실행도 표시도 없다. `PressHUDPolicy`도 같은 플래그를 본다 |
| 키 이름 (D9) | 확인 | 키 이름은 keys에 저장하고, 비우면 항목을 지운다(6.1). "바인딩 삭제"는 bindings만 지운다. 테스트가 있다 |
| 대상 앱 목록 세 가지, Bundle ID 저장 (8.3) | 확인 | 실행 중인 앱, Spotlight `NSMetadataQuery`(com.apple.application-bundle)로 얻은 설치 앱, "다른 앱 선택…"(NSOpenPanel). 폴더를 직접 훑지 않는다. 저장은 app{bundleId,name}이다. Lightroom이 목록에 보이는지는 사용자 확인 4 |
| 칸 상태 (화면 설계 9절) | 확인 | `CellInfo.make`: 비어 있음 / 앱+동작(색 막대, LED 켬·끔, 실행 중이면 옅게 칠함) / 동작 미지정(LED 꺼짐) / 선택 / 키 찾음 / 앱 미설치. 동작 미지정 칸의 LED는 6.3대로 꺼짐 |
| LED 기본값 (D5) | 확인 | 같은 앱의 다른 키 색 → 다른 바인딩이 쓰지 않은 "라벨이 잘 보이는 색" 중 첫 번째 → FFFFFF. 팔레트 값은 D10 표와 같다 |
| 권한 배너 | 코드 확인 | AXIsProcessTrusted가 false면 상단 배너와 "시스템 설정 열기"를 보인다. 창이 뜰 때와 앱이 활성화될 때 다시 확인한다(폴링 없음) |
| D2 | 확인 | 활성화 코드는 설정 창 `NSApp.activate()`뿐이다. "실행해 보기"는 자리만 있다 |
| 범위 밖 변경 | 없음 | P6b 경미 사항(설정 창이 열린 사이 끝난 실패)은 "표시가 안 떴고 일시 정지가 아니면 알림"으로 처리했다 |

## 사용자 결정 (2026-11-27)
- 일시 정지 중 키 찾기: Q3가 막는 것은 동작 실행과 키 누름 표시다. 키 찾기는 설정 편집 기능이므로 일시 정지 중에도 칸을 선택한다. 입력 차단은 그대로
- 키 하나 편집에서 대상 앱 변경: 키 하나 편집에도 Q2를 적용한다. 동작이 있는 키의 대상 앱을 바꾸면 확인 후 동작을 지운다. 확인에서 취소하면 앱 변경도 취소한다

## 문제

| 심각도 | 파일:줄 | 근거 | 내용 | 고치는 방향 |
|---|---|---|---|---|
| 주요 | Clasp/Coordinator/Coordinator.swift `handleKey` | 사용자 결정, Q3·Q5 | 일시 정지 검사가 설정 창 검사보다 먼저라, 일시 정지 중에는 키 찾기도 하지 않는다 | 설정 창이 열려 있으면 일시 정지와 관계없이 `onKeyFound`를 부른다. 일시 정지 중 동작 실행·표시 없음은 그대로 둔다 |
| 주요 | Clasp/UI/KeyEditorView.swift (대상 앱 선택) / Clasp/Domain/KeyEdit.swift | 사용자 결정, 8.2 Q2 | 키 하나 편집에서 대상 앱을 바꿔도 동작이 남는다 | 동작이 있는 키의 앱을 다른 bundleId로 바꾸면 확인을 띄운다. 확인하면 동작을 지우고(동작 미지정) 앱을 바꾼다. 취소하면 앱 변경도 취소한다. draft에만 반영되고 저장 전에는 설정 파일이 그대로다 |
| 주요 | Clasp/ClaspApp.swift `applicationShouldTerminate` | Q4 "저장 안 한 변경이 있으면 창을 닫을 때 물음" | Cmd+Q나 메뉴 "종료"로 끝내면 저장하지 않은 draft를 묻지 않고 버린다 | 종료 요청 때 draft에 변경이 있으면 설정 창을 앞으로 내고 같은 질문(저장 / 저장 안 함 / 취소)을 띄운다. 취소면 종료하지 않는다. 그 뒤 기존 LED 끄기 흐름을 탄다 |
| 경미 | Clasp/Domain/KeyEdit.swift `incompleteNote` | Q1 | 미완성 동작(메뉴 경로 빈칸 등)은 안내만 하고 "동작 미지정"으로 저장된다 | 그대로 둔다(안내 문구가 있다). 사용자 확인 때 불편하면 저장을 막는 방식으로 바꿀 수 있다 |
