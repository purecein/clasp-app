# P7g-3 화면 문구 수정

`Clasp/UI/LEDEffectEditorView.swift`의 `pressFlashHelp`에서 `.pressLightUp` 분기의 안내 문구 한 줄을 수정했다.

> 처음 켜짐 → 누르면 서서히 꺼짐. 꺼진 상태에서 누르면 완전히 켜진 뒤 서서히 꺼짐.

`main`의 `git diff -- docs/clasp-design.md`는 비어 있었다. D14 표의 변경은 이미 커밋 `1e8930f`에 반영되어 있었다. 표 끝에는 마침표가 생략되어 있어, 화면 문구에는 위임 요청에 명시된 끝 마침표를 적용했다. `config.json`을 제외한 소스 검색에서 이전 안내 문구를 검증하는 테스트를 찾지 못했다.

## 검증

```sh
xcodebuild -project Clasp.xcodeproj -scheme Clasp -destination 'platform=macOS' -derivedDataPath /tmp/clasp-codex-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
```

- 빌드 성공. 오류 0건, 경고 1건. `AppIntents.framework` 의존성이 없어 메타데이터 추출을 건너뛰었다. 로그는 `/tmp/clasp-p7g-3-build.log`에 있다.
- `git diff --check`를 통과했다. Python으로 D14 표의 문구에 요청된 끝 마침표를 붙여 Swift 문자열과 일치함을 확인했다.
- 변경 리뷰에서 문자열 리터럴 한 줄만 바뀌었음을 확인했다. 메모리·리소스 수명, 동시성, 보안 관련 로직에 변경이 없어 해당 동적 검사는 적용하지 않았다. 별도 정적 분석기는 실행하지 않았다.
- 자동 테스트 및 실행 회귀 검증은 `NOT_VERIFIED`이며 Claude가 실행한다. 앱 실행, 장치 쓰기, `config.json` 접근 및 Git 기록 변경을 수행하지 않았다.

## 인수 검증

Claude가 최신 빌드의 LED 편집 화면에서 `누르면 반응` → `한 번 깜박` → `바로`를 선택해 위 문구가 표시되는지 확인한다. `서서히` 및 다른 반응 모양의 안내 문구와 배치도 기존 화면과 비교한다.
