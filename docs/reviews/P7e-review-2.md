# P7e 검증 보고 2 (사용자 요청: 설정 창을 ⌘Tab에 표시)

- 대상: f4ebbcb..b771bc5 (`[P7e] 설정 창이 열린 동안 ⌘Tab·Dock에 표시`)
- 계기: 사용자 보고. 설정 창이 ⌘Tab에 나오지 않는다(LSUIElement, N1). 사용자 결정: 설정 창이 열린 동안만 .regular, 닫으면 .accessory
- 판정: **통과**

## 확인한 것
- 활성화 정책을 바꾸는 코드는 `ActivationPolicyController` 한 곳이다(grep: `setActivationPolicy` 1곳). Info.plist LSUIElement는 그대로라 시작은 메뉴바 앱이다
- 창이 보이면(`windowShown`) .regular, 최소화 중에는 .regular를 유지한다(Dock에서 다시 열기). 닫히면(`windowClosed`) 다음 런루프에서 .accessory로 돌린다. 그 사이 다시 보이면 세대 번호로 유지한다
- Dock 아이콘을 누르면 `applicationShouldHandleReopen`이 설정 창을 다시 보인다(Clasp 자신의 창이라 D2와 무관)
- D2: 대상 앱 활성화는 여전히 TrialRunner 한 곳이다. 키 처리·PressHUD 경로는 바뀌지 않았다. 종료 흐름 코드도 바뀌지 않았다
- implementer 실행 로그: 창이 열리면 "활성화 정책 regular 설정 성공", 닫히면 "accessory 설정 성공"
- 테스트 성공, Swift 경고 없음. 범위 밖 변경 없음
- 남은 확인: ⌘Tab 목록에 실제로 나오는지, .regular 상태에서 실행해 보기(②), Dock 아이콘 클릭은 사용자가 본다. Dock 아이콘 이미지는 비어 있을 수 있다(범위 밖)
