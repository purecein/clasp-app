# Clasp 키 동작 사전조사

Clasp에서 특정 키에 지정할 동작(앱별 단축 기능)을 조사해 누적 기록하는 문서.
항목은 생각날 때마다 아래 "조사 목록"에 추가한다.

## 기록 원칙
- 확인한 사실과 미확인 사항을 구분해서 적는다. (미확인은 `[미확인]` 표시)
- 출처가 있는 내용은 출처를 남긴다.
- Lightroom은 **Lightroom Classic만** 대상으로 한다. (클라우드 버전 Lightroom은 조사 범위 아님)
- **외부(서드파티) 플러그인은 조사에서 제외한다.** 단, **직접 제작하는 자체 플러그인**은 바이브코딩으로 구현 가능한 범위일 때 후보로 포함한다.
- 호출 방식은 아래 분류 중 하나로 정리한다.
  - **기본 단축키**: 앱이 기본 제공하는 키 조합을 Clasp이 전송
  - **메뉴 호출**: 메뉴 경로를 직접 실행 (접근성 API, AppleScript, 시스템 단축키 지정 등)
  - **UI 조작**: 메뉴에 없는 UI 요소(드롭다운 등)를 접근성 API 등으로 직접 조작
  - **자체 플러그인**: 앱 SDK로 직접 만든 플러그인을 호출
  - **불가**: 현재 확인된 방법 없음

## 조사 템플릿

```
### [앱명] – [동작명]
- 목적:
- 가능 여부: 가능 / 조건부 / 불가 / 미확인
- 호출 방식:
- 기본 단축키:
- 제약·주의:
- 미확인 사항:
- 출처:
```

---

## 조사 목록

### Lightroom Classic – 특정 프리셋으로 즉시 내보내기
- 목적: 키 하나로 내보내기 대화상자 없이, 지정한 내보내기 프리셋으로 선택한 사진을 바로 내보내기
- 가능 여부: **조건부 가능** (프리셋 전용 단축키는 없음, 메뉴 호출 필요)
- 호출 방식: 메뉴 호출
  - `File > Export with Preset > (프리셋명)`: 대화상자 없이 해당 프리셋으로 내보냄
  - 그리드에서 사진 우클릭 후 `Export > (프리셋명)`도 동일 동작
- 관련 기본 단축키
  - 내보내기 대화상자 열기: Ctrl+Shift+E (Win) / Cmd+Shift+E (Mac)
  - Export with Previous: Ctrl+Alt+Shift+E (Win) / Cmd+Option+Shift+E (Mac)
- 제약·주의
  - Export with Preset 항목에는 기본 단축키가 없고, Lightroom Classic은 자체 단축키 커스터마이징을 지원하지 않음 (2011년부터 기능 요청 중)
  - Export with Previous는 "마지막 내보내기 설정"에 의존함. Adobe 도움말은 직접 설정한 가장 최근 내보내기 세션 기준으로 동작하며, 그렇지 않으면 프리셋과는 동작하지 않는다고 설명함. 사용자 프리셋 사용 후 그 이전 설정이 쓰이는 버그 보고가 있었음(수정됨 표시). 특정 프리셋 고정 용도로는 부적합
  - 프리셋의 Export To가 "Choose Folder Later"이면 사용 시 폴더를 물어봄. 완전 무대화상자 실행을 원하면 프리셋에 폴더를 지정해 둘 것
- 구현 후보
  1. Mac 시스템 설정 > 키보드 > 단축키 > 앱 단축키로 메뉴 이름에 단축키 지정 (Lightroom Queen 글을 인용한 커뮤니티 답변에서 안내) — `[미확인]` 하위 메뉴 항목(Export with Preset > 프리셋명)에서 실제로 동작하는지
  2. 접근성(Accessibility) API 또는 AppleScript로 메뉴 항목 직접 클릭 — `[미확인]` Clasp에서 테스트 필요
- 미확인 사항
  - 위 구현 후보 1, 2의 실제 동작 여부
- 출처
  - https://www.dummies.com/article/how-to-export-your-photos-from-adobe-lightroom-classic-264695
  - https://helpx.adobe.com/au/lightroom-classic/desktop/export-photos/export-presets-settings-plug-ins.html
  - https://community.adobe.com/t5/lightroom-classic-bugs/p-export-with-previous-fails-when-using-using-a-user-preset/idi-p/12249195
  - https://community.adobe.com/t5/lightroom-classic-discussions/keyboard-shortcut-wish/td-p/14562378
  - https://community.adobe.com/feature-requests-676/p-allow-for-keyboard-shortcut-customization-666358/index5.html
  - https://community.adobe.com/t5/lightroom-classic-discussions/keyboard-shortcuts/m-p/9999317

### Lightroom Classic – 특정 비율(예: 4:5)로 자르기 영역 선택 (확정 직전까지)
- 목적: 키 하나로 Crop 도구를 열고 4:5 비율로 잡힌 크롭 영역 상태까지 진행. 크롭 확정(적용)은 사용자가 직접 함
- 가능 여부: **조건부 가능** (비율별 전용 단축키는 없음)
- 호출 방식: 기본 단축키 + UI 조작 조합 / 자체 플러그인
- 관련 기본 단축키 (Classic)
  - `R`: Crop Overlay 도구 열기 (모든 모듈에서 동작)
  - `X`: 크롭 방향 전환 (가로 ↔ 세로)
  - `A`: Constrain Aspect Ratio(비율 잠금) 켜기/끄기
  - `Shift+A`: 직전에 선택했던 사진의 크롭 비율을 현재 사진에 적용
  - `O`: 크롭 가이드 오버레이 전환
- 확인된 사실
  - 비율 프리셋 목록에 `4 x 5 / 8 x 10`이 기본 포함됨. 직접 입력(Enter Custom)한 비율은 최근 5개까지만 저장됨
  - Aspect Ratio 드롭다운을 연 상태에서는 위/아래 방향키로 항목을 고르고 Enter로 선택 가능 (Adobe 커뮤니티 답변)
  - 비율별 개별 단축키는 없음 (Adobe 커뮤니티 답변, 기능 요청 글 다수)
  - 크롭 비율·위치는 Develop 프리셋으로 저장할 수 없음
  - Library의 Quick Develop 패널 Crop Ratio는 선택한 사진들에 크롭을 바로 적용하는 방식이라, "영역 선택 상태까지만"이라는 요구와는 다름
- 구현 후보
  1. **Clasp이 키 시퀀스를 직접 전송**: `R` → Aspect Ratio 드롭다운 열기 → `4 x 5 / 8 x 10` 선택 → 필요 시 `X`. 드롭다운은 마우스 클릭 요소라 접근성 API 등으로 UI 요소를 직접 조작해야 함
  2. **자체 Lightroom 플러그인 (Lua SDK)**: 플러그인이 크롭 도구를 선택(`LrDevelopController.selectTool("crop")`)하고 `CropLeft/Right/Top/Bottom` 값을 `LrDevelopController.setValue`로 직접 설정. 4:5 영역은 플러그인이 이미지 크기로 계산해야 함. 플러그인 메뉴 항목을 만들면 Clasp이 메뉴 호출로 실행 가능 (아래 "자체 플러그인 메모" 참고)
- 자체 플러그인 방식의 제약
  - **UI의 Aspect 드롭다운처럼 비율을 직접 지정하는 문서화된 API는 없음** (John Rellis 답변, 2022). 크롭 사각형을 계산해서 넣어야 함
  - `CropAngle`을 바꾸면 같은 사각형 좌표라도 결과 비율이 달라짐 (Adobe 커뮤니티). 각도 0 기준으로 단순 계산하는 것이 안전. 이미 기울기 보정이 된 사진은 별도 처리 필요 `[미확인]`
  - 플러그인으로 크롭 값을 설정하면 이후 크롭 도구에서 비율 잠금이 풀려 모서리를 끌 때 Original 비율로 돌아가는 버그가 보고됨 (LR 8.3.1 기준). 현재 버전에서 수정되었는지 `[미확인]`. "영역을 잡아 주고 사용자가 미세 조정"하는 흐름에 직접 영향을 주므로 반드시 테스트할 것
  - Select Subject/Sky 실행 중에는 `getValue()`가 nil을 반환하고 `setValue()`가 무시될 수 있다는 보고가 있음
- 미확인 사항
  - 드롭다운 목록 내 `4 x 5 / 8 x 10`의 위치가 사용자 직접 입력 비율에 따라 바뀌는지, 방향키 선택이 안정적인지
  - 사진이 가로/세로일 때 4:5 선택 후 초기 방향이 어떻게 잡히는지 (가이드 중 `X` 전환이 필요하다는 서술은 있음)
  - Aspect Ratio 드롭다운을 여는 단축키 존재 여부
  - 자체 플러그인: 이미지 원본/크롭 후 크기를 가져오는 정확한 API, 위 비율 잠금 버그의 현재 상태, 크롭 도구가 열린 상태로 값을 설정했을 때의 화면 반영 동작
- 출처
  - https://jkost.com/blog/2024/08/crop-and-straighten-images-in-lightroom-classic.html
  - https://helpx.adobe.com/ie/lightroom-classic/desktop/help/crop-rotate-straighten.html
  - https://community.adobe.com/questions-680/keyboard-shortcut-for-changing-aspect-ratio-925121
  - https://community.adobe.com/t5/lightroom-classic-ideas/p-ability-to-set-the-default-crop-ratio-in-the-develop-module-crop-tool/idi-p/14330484
  - https://lightroomkillertips.com/10-awesome-lightroom-cropping-shortcut/
  - https://community.adobe.com/questions-675/api-difference-between-cropangle-and-straightenangle-958893
  - https://community.adobe.com/t5/lightroom-classic-discussions/export-photos-with-a-fixed-aspect-ratio/m-p/12854915
  - https://community.adobe.com/bug-reports-674/p-locked-aspect-ratios-don-t-work-with-copy-paste-settings-or-lrdevelopcontroller-663496
  - https://community.adobe.com/t5/lightroom-classic-bugs/sdk-lrdevelopcontroller-getvalue-returns-nil-for-crop-settings-when-user-does-select-sky-subject/idi-p/12754937
  - https://community.adobe.com/t5/lightroom-classic-discussions/q-can-lrdevelopcontroller-setvalue-timing-be-changed-quot-straightenangle-quot/m-p/9906235/highlight/true

### Logic Pro (Mac) – 바운스
- 목적: 키 하나로 프로젝트 바운스 실행
- 가능 여부: **가능** (기본 단축키 존재). 바운스 대화상자 없이 즉시 실행되는지는 `[미확인]`
- 호출 방식: 기본 단축키 (또는 Key Commands 재할당)
- 기본 단축키
  - `Cmd+B`: File > Bounce > Project or Section (프로젝트/구간을 파일로 내보내는 바운스)
  - `Ctrl+B`: Bounce in Place (프로젝트 안에서 선택한 트랙/리전을 오디오로 렌더링. 파일로 나가지 않음)
- 제약·주의
  - `Cmd+B`는 바운스 대화상자를 연 뒤 포맷 등을 고르고 내보내는 방식 (가이드 서술 기준)
  - 용어 구분: Logic에서 "Bounce"는 프로젝트 전체를 스테레오 파일로 내보내는 것, "Export"는 개별 트랙/리전 내보내기를 가리킴 (Berklee 가이드). 어느 쪽 "바운스"가 필요한지 확인 필요
  - 한 치트시트는 `Cmd+B`를 "Bounce Region in Place"로 적었으나, 다른 다수의 자료와 상충함 (Bounce in Place는 `Ctrl+B`로 다수 확인)
  - Key Commands 창(`Option+K`)에서 대부분의 명령을 재할당할 수 있음. 키 조합이 중복되면 충돌 경고가 나오며, 그대로 수락하면 한 조합에 두 명령이 묶여 창에 따라 일부만 동작할 수 있음 (Apple 지원 문서)
- 구현 후보
  - Clasp이 `Cmd+B` 전송 (필요하면 Key Commands에서 다른 조합으로 재할당 후 그 조합을 전송)
- 미확인 사항
  - 바운스 대화상자를 건너뛰고 직전 설정으로 즉시 바운스하는 방법
  - 바운스 설정을 프리셋처럼 저장해 호출하는 방법
  - 현재 Logic Pro 버전에서 `Cmd+B`가 위와 동일한지 (Apple 최신 문서에서 직접 확인하지 못함)
- 출처
  - https://discussions.apple.com/thread/255379278
  - https://beatkitchen.io/guides/logic/23-bouncing-and-export/
  - https://library.berklee.edu/node/336569
  - https://forum.keyboardmaestro.com/t/macro-to-bounce-each-select-track-region-to-an-audio-file/36560
  - https://support.apple.com/en-ie/101929
  - https://help.apple.com/logicpro/mac/9.1.6/en/logicpro/usermanual/chapter_8_section_4.html

### Logic Pro (Mac) – MIDI 내보내기 (전체 / 선택한 것만)
- 목적: 프로젝트의 MIDI를 전체 또는 선택한 것만 표준 MIDI 파일로 내보내기
- 가능 여부: **조건부 가능** (선택 내보내기는 전용 명령이 있음. "전체"는 전용 명령 없이 전체 리전을 선택한 뒤 내보내는 방식)
- 호출 방식: 기본 단축키 조합 (키 시퀀스)
- 메뉴 경로
  - `File > Export > Selection as MIDI File`: 선택한 MIDI 리전을 내보냄. 여러 리전을 선택하면 Format 1 MIDI 파일로 저장됨 (Apple 문서)
- 단축키
  - Key Command 이름은 `Export Selection as MIDI File`. 기본 할당은 `Option+Command+E` (Logic Pro 9 매뉴얼 기준. 현재 버전에서도 같은지는 `[미확인]`)
  - 전체 리전 선택: `Cmd+A` (Edit > Select All)
- 동작 정리
  - **선택한 것만**: 내보낼 MIDI 리전(또는 트랙)을 선택 → 위 단축키
  - **전체**: 전체 MIDI 리전 선택(`Cmd+A`) → 위 단축키. Apple 문서도 전체 프로젝트를 MIDI 파일로 내보내는 절차를 "모든 MIDI 리전 선택 후 Selection as MIDI File"로 안내함
- 제약·주의
  - 두 경우 모두 파일 저장 대화상자가 뜸 (목적지/이름 입력 후 저장). 대화상자 없이 즉시 저장되는 방법은 확인하지 못함
  - Apple 문서는 내보내기 전에 준비 단계를 안내함: 리전 매개변수 Normalize, 트랙별 리전 Join, 악기 MIDI 설정을 이벤트로 삽입(Insert Instrument MIDI settings as Events) 등. 결과 파일의 용도에 따라 필요할 수 있음
  - 리전이 하나뿐일 때 Format 0으로 내보내려면 환경설정 > General > Project Handling의 해당 옵션을 켜야 함
  - Mac 문서는 "리전을 선택"하라고 안내함. 반면 비공식 안내(Advanced Soundware)는 트랙 이름을 클릭해 트랙을 선택하라고 적음. 트랙 선택만으로 그 트랙의 리전이 내보내지는지는 `[미확인]`
  - iPad용 Logic Pro에는 내보내기 대화상자에 "Export Selection as MIDI File" 스위치가 있어 전체 MIDI 트랙/선택한 트랙을 고르는 방식. Mac 문서에서는 같은 스위치를 확인하지 못함
- 구현 후보
  - 선택한 것만: Clasp이 `Option+Command+E` 전송
  - 전체: Clasp이 `Cmd+A` → `Option+Command+E` 순서로 전송
- 미확인 사항
  - `Cmd+A`가 오디오 리전까지 선택할 때 내보내기에서 MIDI 리전만 추려지는지
  - `Cmd+A`가 동작하는 포커스 영역(트랙 영역에 포커스가 있어야 하는지) 조건
  - 트랙 선택만으로 충분한지, 항상 리전 선택이 필요한지
  - Format 1 파일에 템포/마커 등 전역 데이터가 포함되는 조건
- 출처
  - https://help.apple.com/logicpro/mac/10.1/en.lproj/lgcp77376cad.html
  - https://help.apple.com/logicpro/mac/9.1.6/en/logicpro/usermanual/chapter_32_section_4.html
  - https://www.manualsdir.com/manuals/547962/apple-logic-pro-9.html?page=1008
  - https://www.dummies.com/article/sharing-your-logic-pro-x-project-with-pro-tools-users-150218
  - https://advancedsoundware.tawk.help/article/logic-pro-midi-exporting
  - https://support.apple.com/guide/logicpro-ipad/lpip53ffa1a7/ipados

---

## 공통 구현 방식 메모
- 앱에 기본 단축키가 없는 동작은 "메뉴 경로 직접 호출"을 기본 후보로 본다. 메뉴 경로는 앱 설정이나 단축키 변경과 무관하게 유지되는 장점이 있다. (단, 앱 언어/버전에 따라 메뉴 이름이 달라질 수 있는지는 항목별 확인 필요 — `[미확인]`)
- 메뉴에 없는 UI 요소(드롭다운 등)를 조작해야 하는 동작은 접근성 API 기반 UI 조작이 필요하다.

## 자체 플러그인 메모 (Lightroom Classic)
- **구조**: 플러그인은 `.lrplugin` 폴더이고, 매니페스트 `Info.lua`와 Lua 스크립트로 구성됨. File > Plug-in Manager에서 폴더를 추가해 설치. 언어는 Lua
- **메뉴 항목**: `Info.lua`에 `LrFileMenuItems`, `LrLibraryMenuItems` 테이블을 추가하면 메뉴 항목이 생김. 예: Library 메뉴 항목은 `Library > Plug-in Extras`에 표시됨. (File 메뉴 항목의 정확한 위치는 `[미확인]`) → Clasp이 이 메뉴 경로를 호출하는 구조 가능
- **단축키**: 플러그인이 단축키를 자동으로 할당할 수는 없음 (Any Menu 문서의 서술). 단축키는 OS 쪽(Mac 시스템 설정 앱 단축키)이나 Clasp에서 처리해야 함
- **카탈로그 접근**: 카탈로그를 다루는 코드는 `LrTasks.startAsyncTask()` 안에서 실행해야 함
- **외부 앱 연동 선례**: LRBridge(오픈소스)는 외부 앱이 로컬 서버를 두고 Lightroom 플러그인이 폴링하며 `LrDevelopController`로 명령을 실행하는 구조. Clasp ↔ 플러그인 연동의 아키텍처 참고용. 단, 이 프로젝트의 패키지 요구사항은 Windows 기준으로 표기되어 있음 `[미확인: Mac 적용 가능 여부]`
- **바이브코딩 적합성 주의**: 문법·구조는 단순한 편이나, Adobe 커뮤니티의 SDK 숙련 사용자(John Rellis)는 2025년 5월 AI로 생성한 초기 플러그인 코드가 "전혀 맞지 않는 부분이 많다"며 AI로 시작하는 것은 시간 낭비라고 의견을 남김. 개인 의견이지만 환각 위험은 현실적이므로 SDK API 레퍼런스(SDK 다운로드 또는 비공식 레퍼런스 사이트)를 모델에 함께 제공하고, Lightroom에서 직접 실행해 검증하는 과정이 필수
- 출처
  - https://akrabat.com/6102
  - https://johnrellis.com/lightroom/anymenu.htm
  - https://github.com/ninoleto/lrbridge
  - https://community.adobe.com/questions-675/a-very-simple-script-lua-failing-982002
  - https://lrc.mcor.dev/
  - https://blog.developer.adobe.com/en/publish/2022/07/lightroom-classic-plugin-support-for-the-adobe-exchange-for-creative-cloud
